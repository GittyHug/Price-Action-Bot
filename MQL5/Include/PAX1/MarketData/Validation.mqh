#ifndef PAX1_DATA_VALIDATION
#define PAX1_DATA_VALIDATION

bool PaxPositive(const double value)
{
   return MathIsValidNumber(value) && value > 0.0;
}

bool PaxVolumeValid(const double minimum,const double maximum,const double step)
{
   if(!PaxPositive(minimum) || !PaxPositive(maximum) || !PaxPositive(step) ||
      maximum < minimum || step > maximum)
      return false;
   const double min_units = minimum / step;
   const double max_units = maximum / step;
   return MathAbs(min_units - MathRound(min_units)) <= 1e-7 &&
          MathAbs(max_units - MathRound(max_units)) <= 1e-7;
}

string PaxTickIssue(const MqlTick &tick,const datetime now,const int max_age)
{
   if(!PaxPositive(tick.bid) || !PaxPositive(tick.ask) || tick.ask < tick.bid)
      return "INVALID_QUOTE";
   if(now <= 0 || tick.time <= 0 || tick.time > now ||
      tick.time_msc <= 0 || tick.time_msc / 1000 != (long)tick.time)
      return "INVALID_TICK_TIME";
   if(now - tick.time > max_age)
      return "STALE_TICK";
   return "";
}

class CPaxQuoteAge
{
private:
   long m_tick_msc;
   ulong m_seen_msc;
   ulong m_initial_age_msc;

public:
   CPaxQuoteAge() { Reset(); }
   void Reset() { m_tick_msc = 0; }

   string Issue(const MqlTick &tick,const datetime server_time,const int max_age,
                const ulong elapsed_msc)
   {
      const string issue = PaxTickIssue(tick,server_time,max_age);
      if(issue != "")
         return issue;
      if(tick.time_msc < m_tick_msc)
         return "QUOTE_OUT_OF_ORDER";
      if(tick.time_msc > m_tick_msc)
      {
         m_tick_msc = tick.time_msc;
         m_seen_msc = elapsed_msc;
         const long initial_age = (long)server_time * 1000 - tick.time_msc;
         m_initial_age_msc = initial_age > 0 ? (ulong)initial_age : 0;
      }
      if(m_initial_age_msc + (elapsed_msc - m_seen_msc) > (ulong)max_age * 1000)
         return "STALE_TICK";
      return "";
   }
};

bool PaxBarValid(const MqlRates &bar)
{
   return bar.time > 0 && PaxPositive(bar.open) && PaxPositive(bar.high) &&
          PaxPositive(bar.low) && PaxPositive(bar.close) &&
          bar.low <= MathMin(bar.open,bar.close) &&
          bar.high >= MathMax(bar.open,bar.close);
}

string PaxBarWindowIssue(const MqlRates &bars[],const int seconds,const datetime as_of)
{
   if(seconds <= 0 || bars[2].time <= 0 || bars[2].time % seconds != 0 ||
      bars[1].time + seconds != bars[2].time ||
      bars[0].time + seconds != bars[1].time ||
      bars[2].time > as_of || as_of >= bars[2].time + seconds)
      return "BAR_ALIGNMENT";
   if(!PaxBarValid(bars[0]) || !PaxBarValid(bars[1]))
      return "INVALID_OHLC";
   return "";
}

string PaxHistoryIssue(const bool synchronized,const int count,const MqlRates &bars[],
                       const int seconds,const datetime as_of)
{
   if(count != 3 || ArraySize(bars) < 3)
      return "MISSING_HISTORY";
   if(!synchronized)
      return "SERIES_UNSYNCHRONIZED";
   return PaxBarWindowIssue(bars,seconds,as_of);
}

string PaxSeriesIssue(const bool synchronized,const int count,const MqlRates &bars[],
                      const int seconds,const datetime as_of,const datetime quote_time)
{
   const string issue = PaxHistoryIssue(synchronized,count,bars,seconds,as_of);
   if(issue != "")
      return issue;
   return quote_time < bars[2].time ? "QUOTE_BEFORE_INTERVAL" : "";
}

struct PaxChartCursor
{
   string symbol;
   datetime last;
};

class CPaxBarCursor
{
private:
   PaxChartCursor m_cursors[];
   int m_selected;

public:
   CPaxBarCursor() { m_selected = -1; }

   bool Select(const string symbol)
   {
      const int count = ArraySize(m_cursors);
      for(int i=0;i<count;i++)
      {
         if(m_cursors[i].symbol == symbol)
         {
            m_selected = i;
            return true;
         }
      }
      if(ArrayResize(m_cursors,count+1) != count+1)
         return false;
      m_cursors[count].symbol = symbol;
      m_cursors[count].last = 0;
      m_selected = count;
      return true;
   }

   datetime Last() const { return m_selected >= 0 ? m_cursors[m_selected].last : 0; }
   bool Advance(const datetime candidate)
   {
      if(m_selected < 0 || candidate <= Last())
         return false;
      m_cursors[m_selected].last = candidate;
      return true;
   }
};

#endif
