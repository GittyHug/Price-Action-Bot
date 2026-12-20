#ifndef PAX1_DETECTOR
#define PAX1_DETECTOR
#include "../MarketStructure/Events.mqh"

interface IPaxEventDetector
{
   // Input history is chronological, closed, and confirmed at or before as_of.
   // Return false if evaluation cannot complete. An empty result is valid.
   bool Detect(const string symbol,const ENUM_TIMEFRAMES timeframe,
               const MqlRates &history[],const datetime as_of,PaxMarketEvent &events[]);
};

#endif
