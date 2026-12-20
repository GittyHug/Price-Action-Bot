#ifndef PAX1_FORECAST_CONTRACTS
#define PAX1_FORECAST_CONTRACTS
#include "../MarketRegime/Classifier.mqh"

enum PaxForecastBias { PAX_BIAS_NEUTRAL, PAX_BIAS_BULLISH, PAX_BIAS_BEARISH };
enum PaxForecastStatus
{
   PAX_FORECAST_WAITING, PAX_FORECAST_CONFIRMED, PAX_FORECAST_INVALIDATED,
   PAX_FORECAST_TARGET_REACHED, PAX_FORECAST_EXPIRED, PAX_FORECAST_SUPERSEDED
};
enum PaxConditionKind
{
   PAX_CONDITION_EVENT, PAX_CONDITION_CLOSE_ABOVE, PAX_CONDITION_CLOSE_BELOW,
   PAX_CONDITION_CLOSE_IN_ZONE
};

struct PaxForecastZone
{
   double lower;
   double upper;
};

struct PaxForecastCondition
{
   PaxConditionKind kind;
   ENUM_TIMEFRAMES timeframe;
   PaxEventKind event_kind;          // For event confirmation only.
   PaxForecastZone zone;            // Boundary or zone for price conditions.
};

struct PaxForecastScenario
{
   string scenario_id;
   PaxForecastBias direction;
   string explanation;
   PaxForecastCondition confirmation[];
   double invalidation_price;
   bool has_entry_zone;
   PaxForecastZone entry_zone;
   bool has_structural_stop;
   double structural_stop;
   PaxForecastZone targets[];
};

struct PaxForecastSource
{
   ENUM_TIMEFRAMES timeframe;
   datetime bar_open_at;
   datetime nominal_close_at;
   datetime observed_confirmed_at;
};

struct PaxForecast
{
   string forecast_id;
   string symbol;
   ENUM_TIMEFRAMES timeframe;
   datetime generated_at;
   PaxForecastSource latest_source;
   PaxRegime regime;
   PaxForecastBias bias;
   PaxForecastScenario primary;
   PaxForecastScenario alternative;
   uint horizon_bars;
   datetime expires_at;
   PaxEvidence evidence[];
   string strategy_version;
   string configuration_version;
   PaxForecastStatus initial_status; // WAITING on every newly issued forecast.
};

struct PaxForecastTransition
{
   string forecast_id;
   ulong sequence;
   PaxForecastStatus status;
   datetime observed_at;
   string scenario_id;
   string reason_code;
   string replacement_forecast_id;
   PaxEvidence evidence[];
};

interface IPaxForecastEngine
{
   // The caller supplies information available as of the generation time.
   bool Evaluate(const string symbol,const ENUM_TIMEFRAMES timeframe,const datetime as_of,
                 const PaxForecastSource &latest_source,const PaxRegimeAssessment &regime,
                 const PaxMarketEvent &events[],PaxForecast &forecasts[]);
};

interface IPaxAnalysisJournal
{
   // Copy the forecast on append and read. A duplicate ID cannot replace it.
   bool AppendForecast(const PaxForecast &forecast);
   bool ReadForecast(const string forecast_id,PaxForecast &forecast);
   // Compare and append against the previous transition sequence atomically.
   bool AppendTransition(const PaxForecastTransition &transition,const ulong expected_sequence);
};

#endif
