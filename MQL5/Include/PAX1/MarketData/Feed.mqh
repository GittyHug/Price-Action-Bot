#ifndef PAX1_FEED
#define PAX1_FEED
#include "Validation.mqh"

struct PaxSymbolSpec
{
   double point;
   double tick_size;
   double tick_value;
   double tick_value_profit;
   double tick_value_loss;
   double contract_size;
   double min_lots;
   double max_lots;
   double volume_step;
   long stops_points;
   long freeze_points;
   long trade_mode;
   long order_mode;
};

struct PaxPermissions
{
   bool terminal;
   bool program;
   bool account;
   bool account_expert;
};

struct PaxFrame
{
   ENUM_TIMEFRAMES timeframe;
   MqlRates previous;
   MqlRates closed;
   datetime nominal_close_at;
};

struct PaxSnapshot
{
   datetime server_time;
   MqlTick quote;
   double spread_points;
   PaxSymbolSpec spec;
   PaxPermissions permissions;
   PaxFrame h1;
   PaxFrame m15;
   PaxFrame m5;
};

bool PaxSupportedPair(const string base,const string quote)
{
   return (base == "EUR" && quote == "USD") ||
          (base == "GBP" && quote == "USD") ||
          (base == "USD" && quote == "JPY");
}

bool PaxChartMatches(const string symbol,const string base,const string quote,
                     const string prefix,const string suffix)
{
   if(!PaxSupportedPair(base,quote))
      return false;
   if(prefix != "" || suffix != "")
      return symbol == prefix + base + quote + suffix;
   return StringFind(symbol,base + quote) >= 0;
}

bool PaxDiscoverChart(const string symbol,const string prefix,const string suffix)
{
   return PaxChartMatches(symbol,SymbolInfoString(symbol,SYMBOL_CURRENCY_BASE),
                          SymbolInfoString(symbol,SYMBOL_CURRENCY_PROFIT),prefix,suffix) &&
          SymbolSelect(symbol,true);
}

bool PaxReadSpec(const string symbol,PaxSymbolSpec &spec)
{
   return SymbolInfoDouble(symbol,SYMBOL_POINT,spec.point) &&
          SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE,spec.tick_size) &&
          SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_VALUE,spec.tick_value) &&
          SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_VALUE_PROFIT,spec.tick_value_profit) &&
          SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_VALUE_LOSS,spec.tick_value_loss) &&
          SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE,spec.contract_size) &&
          SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN,spec.min_lots) &&
          SymbolInfoDouble(symbol,SYMBOL_VOLUME_MAX,spec.max_lots) &&
          SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP,spec.volume_step) &&
          SymbolInfoInteger(symbol,SYMBOL_TRADE_STOPS_LEVEL,spec.stops_points) &&
          SymbolInfoInteger(symbol,SYMBOL_TRADE_FREEZE_LEVEL,spec.freeze_points) &&
          SymbolInfoInteger(symbol,SYMBOL_TRADE_MODE,spec.trade_mode) &&
          SymbolInfoInteger(symbol,SYMBOL_ORDER_MODE,spec.order_mode);
}

string PaxReadFrame(const string symbol,const ENUM_TIMEFRAMES timeframe,
                    const datetime as_of,const datetime quote_time,PaxFrame &frame)
{
   MqlRates bars[3];
   const int count = CopyRates(symbol,timeframe,0,3,bars);
   const bool synchronized = SeriesInfoInteger(symbol,timeframe,SERIES_SYNCHRONIZED) != 0;
   const string issue = PaxSeriesIssue(synchronized,count,bars,PeriodSeconds(timeframe),as_of,quote_time);
   if(issue == "")
   {
      frame.timeframe = timeframe;
      frame.previous = bars[0];
      frame.closed = bars[1];
      frame.nominal_close_at = bars[2].time;
   }
   return issue;
}

string PaxReadSnapshot(const string symbol,const int max_age,const bool tester,CPaxQuoteAge &quote_age,
                       PaxSnapshot &snapshot,ENUM_TIMEFRAMES &failed_frame)
{
   failed_frame = PERIOD_CURRENT;
   const bool have_quote = SymbolInfoTick(symbol,snapshot.quote);
   // Read the terminal's server watermark after sampling the chart quote.
   snapshot.server_time = TimeCurrent();
   if(!have_quote)
      return "NO_TICK";
   if(!SymbolIsSynchronized(symbol))
      return "SYMBOL_UNSYNCHRONIZED";
   const datetime now = snapshot.server_time;
   string issue = tester ? PaxTickIssue(snapshot.quote,now,max_age) :
                           quote_age.Issue(snapshot.quote,now,max_age,GetTickCount64());
   if(issue != "")
      return issue;
   if(!PaxReadSpec(symbol,snapshot.spec))
      return "SPEC_UNAVAILABLE";
   if(!PaxVolumeValid(snapshot.spec.min_lots,snapshot.spec.max_lots,snapshot.spec.volume_step))
      return "INVALID_VOLUME";
   if(!PaxPositive(snapshot.spec.point) || !PaxPositive(snapshot.spec.tick_size) ||
      !PaxPositive(snapshot.spec.tick_value) || !PaxPositive(snapshot.spec.tick_value_profit) ||
      !PaxPositive(snapshot.spec.tick_value_loss) || !PaxPositive(snapshot.spec.contract_size) ||
      snapshot.spec.stops_points < 0 || snapshot.spec.freeze_points < 0)
      return "INVALID_SPEC";

   snapshot.permissions.terminal = TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) != 0;
   snapshot.permissions.program = MQLInfoInteger(MQL_TRADE_ALLOWED) != 0;
   snapshot.permissions.account = AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) != 0;
   snapshot.permissions.account_expert = AccountInfoInteger(ACCOUNT_TRADE_EXPERT) != 0;
   snapshot.spread_points = (snapshot.quote.ask - snapshot.quote.bid) / snapshot.spec.point;

   failed_frame = PERIOD_H1;
   issue = PaxReadFrame(symbol,failed_frame,now,snapshot.quote.time,snapshot.h1);
   if(issue != "")
      return issue;
   failed_frame = PERIOD_M15;
   issue = PaxReadFrame(symbol,failed_frame,now,snapshot.quote.time,snapshot.m15);
   if(issue != "")
      return issue;
   failed_frame = PERIOD_M5;
   return PaxReadFrame(symbol,failed_frame,now,snapshot.quote.time,snapshot.m5);
}

#endif
