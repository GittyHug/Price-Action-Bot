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
   if(now <= 0 || tick.time <= 0 || tick.time > now)
      return "INVALID_TICK_TIME";
   if(now - tick.time > max_age)
      return "STALE_TICK";
   return "";
}

bool PaxBarValid(const MqlRates &bar)
{
   return bar.time > 0 && PaxPositive(bar.open) && PaxPositive(bar.high) &&
          PaxPositive(bar.low) && PaxPositive(bar.close) &&
          bar.low <= MathMin(bar.open,bar.close) &&
          bar.high >= MathMax(bar.open,bar.close);
}

string PaxSeriesIssue(const bool synchronized,const int count,const MqlRates &bars[],
                      const int seconds,const datetime as_of)
{
   if(count != 3 || ArraySize(bars) < 3)
      return "MISSING_HISTORY";
   if(!synchronized)
      return "SERIES_UNSYNCHRONIZED";
   if(seconds <= 0 || bars[2].time <= 0 ||
      bars[1].time + seconds != bars[2].time ||
      bars[0].time + seconds != bars[1].time ||
      bars[2].time > as_of || as_of >= bars[2].time + seconds)
      return "BAR_ALIGNMENT";
   if(!PaxBarValid(bars[0]) || !PaxBarValid(bars[1]))
      return "INVALID_OHLC";
   return "";
}

class CPaxBarCursor
{
private:
   datetime m_last;

public:
   CPaxBarCursor() { m_last = 0; }
   datetime Last() const { return m_last; }
   bool Advance(const datetime candidate)
   {
      if(candidate <= m_last)
         return false;
      m_last = candidate;
      return true;
   }
};

#endif
