#property description "Read-only native diagnostic for local PA-X1 history"

#include "../Include/PAX1/MarketData/Feed.mqh"

input datetime InpAsOf = D'2024.01.10 12:02:00';

void Record(const int receipt,const string row)
{
   Print(row);
   FileWrite(receipt,row);
   FileFlush(receipt);
}

void ProbeSeries(const int receipt,const string symbol,const ENUM_TIMEFRAMES timeframe)
{
   MqlRates rates[3];
   int count = -1;
   bool synchronized = false;
   int copy_error = 0;
   string issue = "";
   for(int attempt=0;attempt<20 && !IsStopped();attempt++)
   {
      ResetLastError();
      count = CopyRates(symbol,timeframe,InpAsOf,3,rates);
      copy_error = GetLastError();
      synchronized = SeriesInfoInteger(symbol,timeframe,SERIES_SYNCHRONIZED) != 0;
      issue = PaxHistoryIssue(synchronized,count,rates,PeriodSeconds(timeframe),InpAsOf);
      if(count == 3 && (synchronized || !TerminalInfoInteger(TERMINAL_CONNECTED)))
         break;
      Sleep(100);
   }
   string payload = "";
   if(count == 3)
   {
      const string window_issue = PaxBarWindowIssue(rates,PeriodSeconds(timeframe),InpAsOf);
      payload = StringFormat(",cache_window_issue=%s,previous=%I64d,closed=%I64d,interval=%I64d",
                             window_issue,(long)rates[0].time,(long)rates[1].time,(long)rates[2].time);
   }
   Record(receipt,StringFormat("PAX1_HISTORY,%s,%s,as_of=%I64d,count=%d,sync=%d,issue=%s,error=%d%s",
                               symbol,EnumToString(timeframe),(long)InpAsOf,count,(int)synchronized,issue,copy_error,payload));
}

int OnStart()
{
   const int receipt = FileOpen("PAX1HistoryProbe.log",FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
   if(receipt == INVALID_HANDLE)
   {
      Print("PAX1_HISTORY_RECEIPT_ERROR,",GetLastError());
      return 1;
   }
   Record(receipt,StringFormat("PAX1_HISTORY_STARTED,connected=%d,server_watermark=%I64d",
                               (int)TerminalInfoInteger(TERMINAL_CONNECTED),(long)TimeCurrent()));
   const string symbols[] = {"EURUSD","GBPUSD","USDJPY"};
   for(int i=0;i<ArraySize(symbols) && !IsStopped();i++)
   {
      const string symbol = symbols[i];
      if(!PaxDiscoverChart(symbol,"",""))
      {
         Record(receipt,"PAX1_SYMBOL,"+symbol+",discovered=0");
         continue;
      }
      PaxSymbolSpec spec = {};
      MqlTick quote = {};
      const bool have_spec = PaxReadSpec(symbol,spec);
      const bool have_quote = SymbolInfoTick(symbol,quote);
      const string quote_issue = have_quote ? PaxTickIssue(quote,TimeCurrent(),120) : "NO_TICK";
      Record(receipt,StringFormat(
         "PAX1_SYMBOL,%s,discovered=1,spec=%d,volume_valid=%d,point=%.10g,tick_size=%.10g,tick_value=%.10g,tick_value_profit=%.10g,tick_value_loss=%.10g,contract_size=%.10g,min=%.8g,max=%.8g,step=%.8g,stops=%I64d,freeze=%I64d,trade_mode=%I64d,order_mode=%I64d,quote_issue=%s",
         symbol,(int)have_spec,(int)(have_spec && PaxVolumeValid(spec.min_lots,spec.max_lots,spec.volume_step)),
         spec.point,spec.tick_size,spec.tick_value,spec.tick_value_profit,spec.tick_value_loss,
         spec.contract_size,spec.min_lots,spec.max_lots,spec.volume_step,spec.stops_points,
         spec.freeze_points,spec.trade_mode,spec.order_mode,quote_issue));
      ProbeSeries(receipt,symbol,PERIOD_H1);
      ProbeSeries(receipt,symbol,PERIOD_M15);
      ProbeSeries(receipt,symbol,PERIOD_M5);
   }
   Record(receipt,"PAX1_HISTORY_FINISHED");
   FileClose(receipt);
   return 0;
}
