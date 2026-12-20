#ifndef PAX1_CLASSIFIER
#define PAX1_CLASSIFIER
#include "../MarketStructure/Events.mqh"

enum PaxRegime { REGIME_UNKNOWN, REGIME_TREND_UP, REGIME_TREND_DOWN, REGIME_RANGE, REGIME_TRANSITION };
enum PaxVolatility { VOLATILITY_UNKNOWN, VOLATILITY_LOW, VOLATILITY_NORMAL, VOLATILITY_HIGH };

struct PaxRegimeAssessment
{
   PaxRegime regime;
   PaxVolatility volatility;
   PaxEvidence evidence;
};

interface IPaxRegimeClassifier
{
   bool Assess(const PaxMarketEvent &events[],const datetime as_of,PaxRegimeAssessment &result);
};

#endif
