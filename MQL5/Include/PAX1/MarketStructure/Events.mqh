#ifndef PAX1_EVENTS
#define PAX1_EVENTS

enum PaxEventKind
{
   SWING_HIGH, SWING_LOW, HIGHER_HIGH, HIGHER_LOW, LOWER_HIGH, LOWER_LOW,
   SUPPORT, RESISTANCE, SUPPLY_CANDIDATE, DEMAND_CANDIDATE,
   BREAK_OF_STRUCTURE, CHANGE_OF_CHARACTER, LIQUIDITY_SWEEP, BREAKOUT,
   RETEST, PRICE_REJECTION, DISPLACEMENT, MOMENTUM, VOLATILITY_CLASSIFICATION,
   RANGE_DETECTION, REGIME_CLASSIFICATION
};

struct PaxEvidence
{
   string symbol;
   ENUM_TIMEFRAMES timeframe;
   datetime first_source_bar;
   datetime last_source_bar;
   datetime detected_at;
   datetime confirmed_at;
   string detector_id;
   string detector_version;
   string reason_code;
};

struct PaxMarketEvent
{
   PaxEventKind kind;
   PaxEvidence evidence;
   double lower_price;
   double upper_price;
   double measurement;
   string classification;
};

#endif
