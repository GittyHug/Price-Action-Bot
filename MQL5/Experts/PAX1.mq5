#property description "PA-X1 Phase 01 market-data foundation"

#include "../Include/PAX1/Core/Configuration.mqh"
#include "../Include/PAX1/MarketData/Feed.mqh"
#include "../Include/PAX1/RiskManagement/Policy.mqh"
#include "../Include/PAX1/Execution/Gate.mqh"
#include "../Include/PAX1/Diagnostics/Logger.mqh"
#include "../Include/PAX1/Strategies/Strategy.mqh"
#include "../Include/PAX1/PriceAction/Detector.mqh"
#include "../Include/PAX1/Persistence/State.mqh"
#include "../Include/PAX1/Forecast/Contracts.mqh"

input PaxMode InpMode = DISABLED;
input string InpSymbolPrefix = "";
input string InpSymbolSuffix = "";
input int InpMaxTickAgeSeconds = 120;
input int InpBrokerUtcOffsetMinutes = 0;
input int InpSessionUtcOffsetMinutes = 0;
input int InpSessionStartMinute = 0;
input int InpSessionEndMinute = 0;
input double InpTradeRiskPercent = 0.10;
input double InpAggregateRiskPercent = 0.50;
input double InpDailyLossPercent = 1.00;
input double InpPeakDrawdownPercent = 5.00;
input int InpMaxPositions = 3;
input int InpMaxSymbolPositions = 1;

PaxConfig settings;
CPaxExecutionGate gate;
CPaxBarCursor cursor;
CPaxQuoteAge observation_quote_age;
string latest_event;
string last_issue;
ENUM_TIMEFRAMES last_failed_frame = PERIOD_CURRENT;

bool Connected()
{
   return MQLInfoInteger(MQL_TESTER) != 0 || TerminalInfoInteger(TERMINAL_CONNECTED) != 0;
}

void ShowStatus(const string readiness)
{
   Comment("PA-X1 ",PAX1_VERSION,"\nMode: ",EnumToString(InpMode),"\nSymbol: ",_Symbol,
           "\nConnection: ",Connected() ? "available" : "disconnected",
           "\nData: ",readiness,"\nTrading authorization: ",gate.Authorized() ? "yes" : "hard-disarmed",
           "\nLatest processed M5 open: ",cursor.Last() > 0 ? TimeToString(cursor.Last(),TIME_DATE|TIME_SECONDS) : "-",
           "\nLatest diagnostic: ",latest_event);
}

int OnInit()
{
   settings.mode = InpMode;
   settings.max_tick_age_seconds = InpMaxTickAgeSeconds;
   settings.session.broker_utc_minutes = InpBrokerUtcOffsetMinutes;
   settings.session.session_utc_minutes = InpSessionUtcOffsetMinutes;
   settings.session.start_minute = InpSessionStartMinute;
   settings.session.end_minute = InpSessionEndMinute;
   PaxRiskPolicy risk = {InpTradeRiskPercent,InpAggregateRiskPercent,InpDailyLossPercent,
                        InpPeakDrawdownPercent,InpMaxPositions,InpMaxSymbolPositions};
   const datetime now = TimeCurrent();
   if(!PaxValidateConfig(settings) || !PaxValidateRisk(risk))
   {
      PaxDiagnostic(now,_Symbol,PERIOD_CURRENT,"configuration","INVALID_CONFIG","ERROR","","CONFIG_BOUNDS");
      return INIT_PARAMETERS_INCORRECT;
   }
   if(!PaxModeAvailable(InpMode,MQLInfoInteger(MQL_TESTER) != 0))
   {
      PaxDiagnostic(now,_Symbol,PERIOD_CURRENT,"configuration","MODE_UNAVAILABLE","ERROR","",EnumToString(InpMode));
      return INIT_PARAMETERS_INCORRECT;
   }
   if(InpMode != DISABLED && !PaxDiscoverChart(_Symbol,InpSymbolPrefix,InpSymbolSuffix))
   {
      PaxDiagnostic(now,_Symbol,PERIOD_CURRENT,"market_data","INVALID_SYMBOL","ERROR","","UNSUPPORTED_OR_UNAVAILABLE");
      return INIT_FAILED;
   }
   if(InpMode != DISABLED && !cursor.Select(_Symbol))
   {
      PaxDiagnostic(now,_Symbol,PERIOD_CURRENT,"core","CURSOR_INIT_FAILED","ERROR","","CURSOR_ALLOCATION");
      return INIT_FAILED;
   }
   if(InpMode != DISABLED && !MQLInfoInteger(MQL_TESTER) && !EventSetTimer(1))
   {
      PaxDiagnostic(now,_Symbol,PERIOD_CURRENT,"core","TIMER_FAILED","ERROR",IntegerToString(GetLastError()),"");
      return INIT_FAILED;
   }
   latest_event = "HARD_DISARMED";
   last_issue = "";
   last_failed_frame = PERIOD_CURRENT;
   observation_quote_age.Reset();
   PaxDiagnostic(now,_Symbol,PERIOD_CURRENT,"execution",latest_event,"INFO",EnumToString(InpMode),"");
   ShowStatus(InpMode == DISABLED ? "disabled" : "waiting");
   return INIT_SUCCEEDED;
}

void Observe()
{
   PaxSnapshot snapshot = {};
   snapshot.server_time = TimeCurrent();
   ENUM_TIMEFRAMES failed_frame = PERIOD_CURRENT;
   string issue = "DISCONNECTED";
   if(Connected())
      issue = PaxReadSnapshot(_Symbol,settings.max_tick_age_seconds,MQLInfoInteger(MQL_TESTER) != 0,
                              observation_quote_age,snapshot,failed_frame);
   const datetime now = snapshot.server_time;
   if(issue != "")
   {
      if(issue != last_issue || failed_frame != last_failed_frame)
      {
         latest_event = "DATA_REJECTED";
         PaxDiagnostic(now,_Symbol,failed_frame,"market_data",latest_event,"WARN","",issue);
      }
      last_issue = issue;
      last_failed_frame = failed_frame;
      ShowStatus(issue);
      return;
   }
   if(last_issue != "" || cursor.Last() == 0)
   {
      latest_event = "DATA_READY";
      PaxDiagnostic(now,_Symbol,PERIOD_CURRENT,"market_data",latest_event,"INFO","","");
   }
   last_issue = "";
   if(cursor.Advance(snapshot.m5.closed.time))
   {
      latest_event = "CLOSED_BAR";
      const string measurements = StringFormat(
         "m5=%I64d m15=%I64d h1=%I64d m5_nominal_close=%I64d m15_nominal_close=%I64d h1_nominal_close=%I64d quote_msc=%I64d bid=%.10g ask=%.10g spread_points=%.8g in_session=%d trade_mode=%I64d order_mode=%I64d terminal_trade=%d program_trade=%d account_trade=%d account_expert=%d",
         (long)snapshot.m5.closed.time,(long)snapshot.m15.closed.time,(long)snapshot.h1.closed.time,
         (long)snapshot.m5.nominal_close_at,(long)snapshot.m15.nominal_close_at,(long)snapshot.h1.nominal_close_at,
         snapshot.quote.time_msc,snapshot.quote.bid,snapshot.quote.ask,snapshot.spread_points,
         (int)PaxInSession(now,settings.session),snapshot.spec.trade_mode,snapshot.spec.order_mode,
         (int)snapshot.permissions.terminal,(int)snapshot.permissions.program,
         (int)snapshot.permissions.account,(int)snapshot.permissions.account_expert);
      PaxDiagnostic(now,_Symbol,PERIOD_M5,"market_data",latest_event,"INFO",measurements,"");
      if(InpMode == SHADOW)
      {
         latest_event = "SHADOW_NO_EVALUATORS";
         PaxDiagnostic(now,_Symbol,PERIOD_M5,"signal_engine",latest_event,"INFO","","NO_STRATEGIES_REGISTERED");
      }
   }
   ShowStatus("ready");
}

void OnTick()
{
   // Tester called on ticks so observation follows the simulated clock.
   if(InpMode != DISABLED && MQLInfoInteger(MQL_TESTER))
      Observe();
}

void OnTimer()
{
   if(InpMode != DISABLED && !MQLInfoInteger(MQL_TESTER))
      Observe();
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   Comment("");
}
