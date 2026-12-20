#include "../Include/PAX1/Core/Configuration.mqh"
#include "../Include/PAX1/MarketData/Feed.mqh"
#include "../Include/PAX1/RiskManagement/Policy.mqh"
#include "../Include/PAX1/Execution/Gate.mqh"
#include "../Include/PAX1/SignalEngine/Proposal.mqh"
#include "../Include/PAX1/Persistence/State.mqh"

int passed = 0;
int failed = 0;

void Check(const bool condition,const string name)
{
   if(condition)
      passed++;
   else
      failed++;
   Print("PAX1_SELFTEST,",condition ? "PASS" : "FAIL",",",name);
}

void OnStart()
{
   PaxConfig config;
   config.mode = OBSERVATION;
   config.max_tick_age_seconds = 120;
   config.session.broker_utc_minutes = 120;
   config.session.session_utc_minutes = -300;
   config.session.start_minute = 22 * 60;
   config.session.end_minute = 3 * 60;
   Check(PaxValidateConfig(config),"valid configuration");
   Check(PaxInSession(D'2026.01.08 06:00',config.session),"overnight session UTC conversion");
   Check(!PaxInSession(D'2026.01.08 10:00',config.session),"exclusive session close");
   config.session.broker_utc_minutes = 900;
   Check(!PaxValidateConfig(config),"invalid UTC offset");
   config.session.broker_utc_minutes = 120;
   config.max_tick_age_seconds = 0;
   Check(!PaxValidateConfig(config),"invalid tick age configuration");

   PaxRiskPolicy risk = {0.10,0.50,1.00,5.00,3,1};
   Check(PaxValidateRisk(risk),"valid percentage point risk limits");
   risk.trade_percent = 10.0;
   Check(!PaxValidateRisk(risk),"reject factor of 100");
   risk.trade_percent = -0.1;
   Check(!PaxValidateRisk(risk),"reject negative risk");
   risk.trade_percent = 0.10;
   risk.aggregate_percent = 0.05;
   Check(!PaxValidateRisk(risk),"reject aggregate below per trade");
   Check(PaxChartMatches("fx.EURUSD.a","EUR","USD","",""),"detect chart affixes");
   Check(PaxChartMatches("fx.EURUSD.a","EUR","USD","fx.",".a"),"validate explicit affixes");
   Check(!PaxChartMatches("EURUSD","EUR","USD","fx.",""),"reject mismatched affixes");
   Check(!PaxChartMatches("XAUUSD","XAU","USD","",""),"reject unsupported market");
   Check(!PaxDiscoverChart("PAX1_SELFTEST_INVALID_SYMBOL","",""),"reject nonexistent terminal symbol");

   CPaxBarCursor cursor;
   Check(cursor.Advance(300) && cursor.Last() == 300,"new bar");
   Check(!cursor.Advance(300),"duplicate bar");
   Check(!cursor.Advance(200) && cursor.Last() == 300,"out of order bar");
   Check(cursor.Advance(600),"subsequent bar");

   MqlTick tick = {};
   tick.time = 1000;
   tick.bid = 1.10;
   tick.ask = 1.11;
   Check(PaxTickIssue(tick,1120,120) == "","fresh tick at boundary");
   Check(PaxTickIssue(tick,1121,120) == "STALE_TICK","stale tick");
   Check(PaxTickIssue(tick,999,120) == "INVALID_TICK_TIME","future tick");
   tick.ask = 1.09;
   Check(PaxTickIssue(tick,1010,120) == "INVALID_QUOTE","crossed quote");
   Check(PaxVolumeValid(0.01,100.0,0.01),"valid volume grid");
   Check(!PaxVolumeValid(0.01,1.0,0),"invalid volume step");
   Check(!PaxVolumeValid(0.015,1.0,0.01),"off grid volume minimum");
   Check(!PaxVolumeValid(0.10,0.05,0.01),"inverted volume range");

   MqlRates bars[3];
   for(int i=0;i<2;i++)
   {
      bars[i].time = (i+1)*3600;
      bars[i].open = 1.10;
      bars[i].high = 1.20;
      bars[i].low = 1.00;
      bars[i].close = 1.15;
   }
   bars[2].time = 10800;
   bars[2].open = 0;
   Check(PaxSeriesIssue(true,3,bars,3600,10900) == "","closed H1 excludes forming OHLC");
   Check(PaxSeriesIssue(true,2,bars,3600,10900) == "MISSING_HISTORY","short history");
   Check(PaxSeriesIssue(false,3,bars,3600,10900) == "SERIES_UNSYNCHRONIZED","unsynchronized series");
   Check(PaxSeriesIssue(true,3,bars,3600,10799) == "BAR_ALIGNMENT","forming H1 cannot confirm early");
   Check(PaxSeriesIssue(true,3,bars,3600,14400) == "BAR_ALIGNMENT","stale latest H1 interval");
   bars[0].time = 3500;
   Check(PaxSeriesIssue(true,3,bars,3600,10900) == "BAR_ALIGNMENT","gap in history");
   bars[0].time = 3600;
   bars[1].high = 1.12;
   Check(PaxSeriesIssue(true,3,bars,3600,10900) == "INVALID_OHLC","inconsistent closed OHLC");

   CPaxExecutionGate gate;
   Check(!gate.Authorized(),"execution gate denies authorization");
   const string id = PaxSetupId(S01_TREND_PULLBACK,"1","EURUSD",PERIOD_M5,600,PAX_LONG,"swing-1");
   Check(id == PaxSetupId(S01_TREND_PULLBACK,"1","EURUSD",PERIOD_M5,600,PAX_LONG,"swing-1"),
         "deterministic setup ID");
   Check(id != PaxSetupId(S01_TREND_PULLBACK,"1","EURUSD",PERIOD_M5,600,PAX_SHORT,"swing-1"),
         "direction changes setup ID");
   Check(id != PaxSetupId(S01_TREND_PULLBACK,"1","EURUSD",PERIOD_M5,600,PAX_LONG,"swing-2"),
         "pattern key changes setup ID");

   datetime decoded = 0;
   Check(PaxDecodeCursor(PaxEncodeCursor(600),decoded) && decoded == 600,"cursor round trip");
   Check(!PaxDecodeCursor("2|600",decoded) && decoded == 600,"reject unknown state version");
   Check(!PaxDecodeCursor("1|600garbage",decoded),"reject malformed state");
   Check(!PaxDecodeCursor("1|-1",decoded),"reject negative timestamp");
   Check(!PaxDecodeCursor("1|32535216000",decoded),"reject out of range timestamp");
   Print("PAX1_SELFTEST_RESULT,passed=",passed,",failed=",failed);
}
