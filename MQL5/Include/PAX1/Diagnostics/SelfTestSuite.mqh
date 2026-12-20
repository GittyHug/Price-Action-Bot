#ifndef PAX1_SELF_TEST_SUITE
#define PAX1_SELF_TEST_SUITE

#include "../Core/Configuration.mqh"
#include "../MarketData/Feed.mqh"
#include "../RiskManagement/Policy.mqh"
#include "../Execution/Gate.mqh"
#include "../SignalEngine/Proposal.mqh"
#include "../Persistence/State.mqh"

int passed = 0;
int failed = 0;
int test_receipt = INVALID_HANDLE;

void Check(const bool condition,const string name)
{
   if(condition)
      passed++;
   else
      failed++;
   const string record = "PAX1_SELFTEST," + (condition ? "PASS" : "FAIL") + "," + name;
   Print(record);
   if(test_receipt != INVALID_HANDLE)
   {
      FileWrite(test_receipt,record);
      FileFlush(test_receipt);
   }
}

int PaxRunSelfTests()
{
   passed = 0;
   failed = 0;
   test_receipt = FileOpen("PAX1SelfTest.log",FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
   if(test_receipt == INVALID_HANDLE)
      Print("PAX1_SELFTEST_RECEIPT_ERROR,",GetLastError());
   else
   {
      FileWrite(test_receipt,"PAX1_SELFTEST_STARTED");
      FileFlush(test_receipt);
   }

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
   Check(PaxModeAvailable(DISABLED,false) && PaxModeAvailable(OBSERVATION,false) &&
         PaxModeAvailable(SHADOW,false),"chart modes available");
   Check(!PaxModeAvailable(BACKTEST,false) && PaxModeAvailable(BACKTEST,true),"backtest is tester only");
   Check(!PaxModeAvailable(DEMO,false) && !PaxModeAvailable(DEMO,true),"demo is always rejected");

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
   Check(cursor.Select("EURUSD"),"select initial symbol cursor");
   Check(cursor.Advance(300) && cursor.Last() == 300,"new bar");
   Check(!cursor.Advance(300),"duplicate bar");
   Check(!cursor.Advance(200) && cursor.Last() == 300,"out of order bar");
   Check(cursor.Advance(600),"subsequent bar");
   Check(cursor.Select("EURUSD") && !cursor.Advance(600),"same-symbol reinitialization preserves cursor");
   Check(cursor.Select("GBPUSD") && cursor.Last() == 0 && cursor.Advance(300),
         "chart symbol switch uses its own cursor");
   Check(cursor.Select("EURUSD") && cursor.Last() == 600 && !cursor.Advance(600),
         "switch back preserves earlier symbol cursor");

   MqlTick tick = {};
   tick.time = 1000;
   tick.time_msc = 1000000;
   tick.bid = 1.10;
   tick.ask = 1.11;
   Check(PaxTickIssue(tick,1120,120) == "","fresh tick at boundary");
   Check(PaxTickIssue(tick,1121,120) == "STALE_TICK","stale tick");
   Check(PaxTickIssue(tick,999,120) == "INVALID_TICK_TIME","future tick");
   tick.time_msc = 999999;
   Check(PaxTickIssue(tick,1000,120) == "INVALID_TICK_TIME","inconsistent millisecond timestamp");
   tick.time_msc = 1000010;
   CPaxQuoteAge quote_age;
   Check(quote_age.Issue(tick,1060,120,5000) == "","prime quote age with delayed initial quote");
   Check(quote_age.Issue(tick,1060,120,65010) == "","monotonic age inclusive boundary");
   Check(quote_age.Issue(tick,1060,120,65011) == "STALE_TICK","stalled server watermark cannot keep quote fresh");
   tick.time_msc = 1000009;
   Check(quote_age.Issue(tick,1060,120,65012) == "QUOTE_OUT_OF_ORDER","reject regressed quote timestamp");
   tick.time = 1060;
   tick.time_msc = 1060010;
   Check(quote_age.Issue(tick,1060,120,65013) == "","new quote renews age");
   quote_age.Reset();
   tick.time = 1000;
   tick.time_msc = 1000010;
   Check(quote_age.Issue(tick,1000,120,65014) == "","chart reinitialization resets quote age");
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
   Check(PaxSeriesIssue(true,3,bars,3600,10900,10830) == "","closed H1 excludes forming OHLC");
   Check(PaxSeriesIssue(true,2,bars,3600,10900,10830) == "MISSING_HISTORY","short history");
   Check(PaxSeriesIssue(false,3,bars,3600,10900,10830) == "SERIES_UNSYNCHRONIZED","unsynchronized series");
   Check(PaxSeriesIssue(true,3,bars,3600,10799,10799) == "BAR_ALIGNMENT","forming H1 cannot confirm early");
   Check(PaxSeriesIssue(true,3,bars,3600,14400,14400) == "BAR_ALIGNMENT","stale latest H1 interval");
   Check(PaxSeriesIssue(true,3,bars,3600,10900,10799) == "QUOTE_BEFORE_INTERVAL",
         "reject quote from before the forming interval");
   for(int i=0;i<3;i++)
      bars[i].time += 60;
   Check(PaxSeriesIssue(true,3,bars,3600,10900,10890) == "BAR_ALIGNMENT",
         "reject contiguous H1 bars off the standard timeframe grid");
   for(int i=0;i<3;i++)
      bars[i].time -= 60;
   bars[0].time = 3500;
   Check(PaxSeriesIssue(true,3,bars,3600,10900,10830) == "BAR_ALIGNMENT","gap in history");
   bars[0].time = 3600;
   bars[1].high = 1.12;
   Check(PaxSeriesIssue(true,3,bars,3600,10900,10830) == "INVALID_OHLC","inconsistent closed OHLC");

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
   const string summary = StringFormat("PAX1_SELFTEST_RESULT,passed=%d,failed=%d",passed,failed);
   Print(summary);
   if(test_receipt != INVALID_HANDLE)
   {
      FileWrite(test_receipt,summary);
      FileClose(test_receipt);
      test_receipt = INVALID_HANDLE;
   }
   return failed;
}

#endif
