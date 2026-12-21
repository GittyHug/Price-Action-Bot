#ifndef PAX2_TERMINAL_HISTORY
#define PAX2_TERMINAL_HISTORY
#include "Engine.mqh"
#include "../Diagnostics/Logger.mqh"

bool PaxParseCalendar(const string definition,PaxCalendarWindow &windows[])
{
   ArrayFree(windows);
   if(definition=="") return true;
   string records[];
   const int count=StringSplit(definition,';',records);
   if(count<1 || count>128 || ArrayResize(windows,count)!=count) return false;
   for(int i=0;i<count;i++)
   {
      string columns[];
      if(StringSplit(records[i],'|',columns)!=3 || (columns[0]!="C" && columns[0]!="O")) return false;
      const datetime start=StringToTime(columns[1]);
      const datetime end=StringToTime(columns[2]);
      if(start<=0 || end<=start || (i>0 && start<windows[i-1].end_at) ||
         TimeToString(start,TIME_DATE|TIME_MINUTES)!=columns[1] ||
         TimeToString(end,TIME_DATE|TIME_MINUTES)!=columns[2]) return false;
      windows[i].start_at=start;
      windows[i].end_at=end;
      windows[i].expected_open=columns[0]=="O";
   }
   return true;
}

class CPaxChartIntelligence
{
private:
   CPaxIntelligenceStream m_streams[5];
   CPaxQuoteAge m_quote_age;
   PaxCalendarWindow m_calendar[];
   PaxIntelRules m_rules;
   ENUM_TIMEFRAMES m_frames[5];
   int m_depths[5];
   datetime m_last_probe[5];
   datetime m_last_interval[5];
   string m_frame_issue[5];
   string m_symbol;
   double m_tick;
   int m_session_start;
   int m_session_length;
   string m_clock_issue;
   bool m_bound;

   string RefreshFrame(const int index,const MqlTick &quote,const datetime now)
   {
      const ENUM_TIMEFRAMES timeframe=m_frames[index];
      const int duration=PeriodSeconds(timeframe);
      const datetime interval=(datetime)SeriesInfoInteger(m_symbol,timeframe,SERIES_LASTBAR_DATE);
      if(m_last_probe[index]>0 && now>=m_last_probe[index] && now-m_last_probe[index]<30 &&
         m_last_interval[index]==interval && now<interval+duration && m_frame_issue[index]=="")
         return "";
      MqlRates rates[];
      const int depth=m_depths[index];
      const int copied=CopyRates(m_symbol,timeframe,0,depth+1,rates);
      if(copied!=depth+1) return "HISTORY_DEPTH_NOT_AVAILABLE";
      if(!SeriesInfoInteger(m_symbol,timeframe,SERIES_SYNCHRONIZED)) return "SERIES_UNSYNCHRONIZED";
      const datetime forming=rates[depth].time;
      if(forming<=0 || forming>quote.time || forming>now || now>=forming+duration)
         return "FORMING_INTERVAL_UNAVAILABLE";

      PaxObservation batch[];
      if(ArrayResize(batch,depth)!=depth) return "HISTORY_ALLOCATION";
      const datetime previous=m_streams[index].Watermark();
      for(int i=0;i<depth;i++)
      {
         batch[i].symbol=m_symbol;
         batch[i].timeframe=timeframe;
         batch[i].rates=rates[i];
         batch[i].nominal_close=rates[i].time+duration;
         batch[i].observed_at=now;
         batch[i].confirmed_at=now;
         batch[i].warmup=previous==0 || i<depth-1;
         batch[i].provenance=batch[i].warmup ? SOURCE_MT5_HISTORY : SOURCE_MT5_QUOTE;
         if(batch[i].nominal_close>forming) return "CLOSED_BAR_OVERLAPS_FORMING";
      }
      const string issue=m_streams[index].Apply(batch,m_calendar);
      if(issue!="") return issue;
      m_last_interval[index]=forming;
      m_last_probe[index]=now;
      if(previous!=0 && previous<m_streams[index].Watermark())
      {
         PaxIntelEvent event;
         int first=m_streams[index].EventsStored();
         while(first>0 && m_streams[index].ReadEvent(first-1,event) && event.trigger_open>previous)
            first--;
         for(int i=first;i<m_streams[index].EventsStored();i++)
         {
            if(!m_streams[index].ReadEvent(i,event) || event.warmup_confirmation) continue;
            PaxDiagnostic(event.confirmed_at,m_symbol,timeframe,"intelligence",EnumToString(event.kind),"INFO",
                          event.id+" "+event.classification,"");
         }
      }
      return "";
   }

public:
   CPaxChartIntelligence() { m_bound=false; }

   bool Prepare(const PaxIntelRules &rules,const int &depths[],const string calendar,
                const int session_start,const int session_length)
   {
      if(ArraySize(depths)!=5 || !PaxIntelRulesValid(rules) || !PaxParseCalendar(calendar,m_calendar)) return false;
      for(int i=0;i<5;i++)
      {
         if(depths[i]<PaxWarmup(rules)+rules.volatility_bars || depths[i]>5000) return false;
         m_depths[i]=depths[i];
      }
      m_frames[0]=PERIOD_D1;
      m_frames[1]=PERIOD_H4;
      m_frames[2]=PERIOD_H1;
      m_frames[3]=PERIOD_M15;
      m_frames[4]=PERIOD_M5;
      m_rules=rules;
      m_session_start=session_start;
      m_session_length=session_length;
      m_quote_age.Reset();
      m_clock_issue="";
      m_bound=false;
      return true;
   }

   void Refresh(const string symbol,const bool connection,const bool tester,const int max_age,
                const PaxExecutionDataStatus execution_data,PaxIntelligenceSnapshot &view)
   {
      ZeroMemory(view);
      view.symbol=symbol;
      view.observed_at=TimeCurrent();
      view.execution_data=execution_data;
      string clock_issue="DISCONNECTED";
      if(connection)
      {
         MqlTick quote={};
         if(!SymbolInfoTick(symbol,quote))
            clock_issue="NO_TICK";
         else if(!SymbolIsSynchronized(symbol))
            clock_issue="SYMBOL_UNSYNCHRONIZED";
         else
         {
            view.observed_at=TimeCurrent();
            clock_issue=tester ? PaxTickIssue(quote,view.observed_at,max_age) :
                                 m_quote_age.Issue(quote,view.observed_at,max_age,GetTickCount64());
         }
         if(clock_issue=="")
         {
            const double tick=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
            if(!PaxPositive(tick)) clock_issue="TICK_SIZE_UNAVAILABLE";
            else if(m_bound && (symbol!=m_symbol || tick!=m_tick)) clock_issue="STREAM_IDENTITY_CHANGED";
            else if(!m_bound)
            {
               m_tick=tick;
               m_symbol=symbol;
               m_bound=true;
               for(int i=0;i<5;i++)
               {
                  m_last_probe[i]=0;
                  m_last_interval[i]=0;
                  m_frame_issue[i]="";
                  if(!m_streams[i].Configure(symbol,m_frames[i],m_depths[i],tick,m_rules,m_session_start,m_session_length))
                     m_bound=false;
               }
               if(!m_bound) clock_issue="INTELLIGENCE_STREAM_ALLOCATION";
            }
         }
         if(clock_issue=="")
         {
            for(int i=0;i<5;i++)
            {
               const bool seeded=m_streams[i].Watermark()!=0;
               const string frame_issue=RefreshFrame(i,quote,view.observed_at);
               if(frame_issue!=m_frame_issue[i] || (!seeded && frame_issue==""))
                  PaxDiagnostic(view.observed_at,symbol,m_frames[i],"intelligence",
                                frame_issue=="" ? "CONNECTED_ANALYSIS_READY" : "HISTORY_UNREADY",
                                frame_issue=="" ? "INFO" : "WARN","",frame_issue);
               m_frame_issue[i]=frame_issue;
            }
         }
      }
      if(clock_issue!=m_clock_issue && clock_issue!="")
         PaxDiagnostic(view.observed_at,symbol,PERIOD_CURRENT,"intelligence","ANALYSIS_UNREADY","WARN","",clock_issue);
      m_clock_issue=clock_issue;
      for(int i=0;i<5;i++)
      {
         if(m_bound)
            m_streams[i].Snapshot(clock_issue=="" && m_frame_issue[i]=="",view.frames[i]);
         view.frames[i].timeframe=m_frames[i];
      }
      PaxSummarizeDirection(view,true);
   }

   bool ReadEvent(const ENUM_TIMEFRAMES timeframe,const int index,PaxIntelEvent &event)
   {
      for(int i=0;i<5;i++)
         if(m_bound && m_frames[i]==timeframe) return m_streams[i].ReadEvent(index,event);
      return false;
   }

   int EventCount(const ENUM_TIMEFRAMES timeframe)
   {
      for(int i=0;i<5;i++)
         if(m_bound && m_frames[i]==timeframe) return m_streams[i].EventsStored();
      return 0;
   }
};

#endif
