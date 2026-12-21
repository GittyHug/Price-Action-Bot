#ifndef PAX2_TYPES
#define PAX2_TYPES
#include "../MarketData/Validation.mqh"
#include "../MarketRegime/Classifier.mqh"

#define PAX_RULE_VERSION "0.2.0"
#define PAX_EVENT_CAP 1024
#define PAX_ZONE_CAP 24
#define PAX_LEVEL_CAP 16
enum PaxTrend { STRUCT_UNKNOWN, STRUCT_BULLISH, STRUCT_BEARISH, STRUCT_RANGING, STRUCT_TRANSITION };
enum PaxScale { SCALE_INTERNAL, SCALE_EXTERNAL };
enum PaxGap { GAP_NONE, GAP_DECLARED_CLOSURE, GAP_UNKNOWN, GAP_EXPECTED_OPEN };
enum PaxHistoryStatus { HISTORY_EMPTY, HISTORY_WARMING, HISTORICAL_ANALYSIS_READY };
enum PaxConnectionStatus { CONNECTED_ANALYSIS_UNAVAILABLE, CONNECTED_ANALYSIS_READY };
enum PaxExecutionDataStatus { EXECUTION_DATA_UNAVAILABLE, EXECUTION_DATA_READY };
enum PaxSource { SOURCE_FIXTURE, SOURCE_MT5_HISTORY, SOURCE_MT5_QUOTE };
enum PaxIntelKind
{
   INT_SWING, INT_PROGRESSION, INT_BOS, INT_CHOCH, INT_TRANSITION_CONFIRMED,
   INT_TRANSITION_FAILED, INT_WICK, INT_REPEAT_TEST, INT_SWEEP, INT_ZONE,
   INT_ZONE_REACTION, INT_ZONE_FLIP, INT_ZONE_INVALID, INT_CANDLE, INT_BASE_ZONE, INT_GAP
};
enum PaxZoneKind { Z_SUPPORT, Z_RESISTANCE, Z_DEMAND, Z_SUPPLY };
enum PaxZoneState { Z_FRESH, Z_TESTED, Z_PARTIALLY_PENETRATED, Z_INVALID };
enum PaxLevelOrigin { LEVEL_SWING, LEVEL_EQUAL, LEVEL_RANGE, LEVEL_DAY, LEVEL_SESSION };
enum PaxCandleFlag
{
   C_BULL_REJECT=1, C_BEAR_REJECT=2, C_BULL_ENGULF=4, C_BEAR_ENGULF=8,
   C_INSIDE=16, C_OUTSIDE=32, C_COMPRESSED=64, C_DISPLACED=128,
   C_MOMENTUM_LOSS=256, C_INDECISION=512
};

struct PaxIntelRules
{
   int left;
   int right;
   int external_multiplier;
   int equal_ticks;
   int break_ticks;
   int volatility_bars;
   int reaction_separation;
   double zone_range_fraction;
   bool prominence;
};

void PaxDefaultIntelRules(PaxIntelRules &rules)
{
   rules.left=2;
   rules.right=2;
   rules.external_multiplier=2;
   rules.equal_ticks=0;
   rules.break_ticks=1;
   rules.volatility_bars=8;
   rules.reaction_separation=3;
   rules.zone_range_fraction=0.15;
   rules.prominence=true;
}

int PaxWarmup(const PaxIntelRules &rules)
{
   return MathMax((rules.left+rules.right)*rules.external_multiplier+1,rules.volatility_bars+2);
}

bool PaxIntelRulesValid(const PaxIntelRules &rules)
{
   return rules.left>=1 && rules.left<=12 && rules.right>=1 && rules.right<=12 &&
          rules.external_multiplier>=2 && rules.external_multiplier<=4 &&
          rules.equal_ticks>=0 && rules.equal_ticks<=20 && rules.break_ticks>=0 &&
          rules.break_ticks<=50 && rules.volatility_bars>=3 && rules.volatility_bars<=100 &&
          rules.reaction_separation>=1 && rules.reaction_separation<=100 &&
          PaxPositive(rules.zone_range_fraction) && rules.zone_range_fraction<=2.0;
}

struct PaxObservation
{
   string symbol;
   ENUM_TIMEFRAMES timeframe;
   MqlRates rates;
   datetime nominal_close;
   datetime observed_at;
   datetime confirmed_at;
   PaxSource provenance;
   bool warmup;
};

// Entire intervals use the same broker wall-clock domain as the bars.
struct PaxCalendarWindow
{
   datetime start_at;
   datetime end_at;
   bool expected_open;
};

PaxGap PaxClassifyGap(const datetime previous_close,const datetime next_open,
                      const PaxCalendarWindow &calendar[])
{
   if(previous_close==next_open)
      return GAP_NONE;
   for(int i=0;i<ArraySize(calendar);i++)
      if(calendar[i].start_at<=previous_close && calendar[i].end_at>=next_open)
         return calendar[i].expected_open ? GAP_EXPECTED_OPEN : GAP_DECLARED_CLOSURE;
   return GAP_UNKNOWN;
}

struct PaxCandleStats
{
   double range;
   double body;
   double upper;
   double lower;
   double body_ratio;
   double upper_ratio;
   double lower_ratio;
   double close_position;
   double relative_range;
   double overlap;
   int direction;
   int flags;
};

struct PaxIntelEvent
{
   string id;
   string reference_id;
   string configuration_version;
   PaxIntelKind kind;
   PaxScale scale;
   int side;
   string classification;
   PaxObservation source;
   datetime trigger_open;
   datetime confirmed_at;
   bool warmup_confirmation;
   double level;
   double close_price;
   double measurement;
   double wick;
   double close_position;
   double rejection_strength;
   PaxTrend trend;
   PaxRegime regime;
};

struct PaxPivot
{
   string id;
   PaxObservation source;
   datetime eligible_open;
   datetime eligible_at;
   double price;
   bool broken;
   bool repeat_reported;
   bool left_broken_side;
};

struct PaxStructure
{
   PaxPivot high;
   PaxPivot low;
   PaxPivot protected_level;
   PaxPivot transition_level;
   int last_side;
   int high_move;
   int low_move;
   bool high_classified;
   bool low_classified;
   PaxTrend trend;
   PaxTrend prior;
   int transition_side;
   datetime transition_at;
};

struct PaxZone
{
   string id;
   PaxZoneKind kind;
   PaxZoneState state;
   PaxObservation source;
   datetime created_at;
   int eligible_index;
   double lower;
   double upper;
   int reactions;
   int last_reaction;
   int flips;
   int age_bars;
   long age_seconds;
};

struct PaxLiquidityLevel
{
   string id;
   PaxLevelOrigin origin;
   int side;
   double price;
   datetime eligible_at;
   int eligible_index;
   bool spent;
};

struct PaxPeriodLevels
{
   datetime start_at;
   PaxObservation high_source;
   PaxObservation low_source;
};

struct PaxRegimeThresholds
{
   double volatility_low;
   double volatility_high;
   double trend_min_efficiency;
   double trend_max_overlap;
   double range_max_efficiency;
   double range_min_overlap;
   double range_min_compression;
   int range_min_reactions;
};

struct PaxContext
{
   string version;
   PaxRegimeThresholds thresholds;
   PaxRegime regime;
   PaxVolatility volatility;
   double efficiency;
   double overlap;
   double mean_range;
   double normalized_range;
   double compression;
   int displacement_count;
   int boundary_reactions;
   string reason;
};

struct PaxFrameAnalysis
{
   ENUM_TIMEFRAMES timeframe;
   PaxHistoryStatus history;
   PaxConnectionStatus connected;
   PaxTrend internal_state;
   PaxTrend external_state;
   PaxContext context;
   datetime processed_open;
   datetime observed_at;
   PaxPivot last_high;
   PaxPivot last_low;
   PaxPivot protected_level;
   PaxIntelEvent last_bos;
   PaxIntelEvent last_choch;
   PaxIntelEvent last_sweep;
   PaxIntelEvent recent_sweeps[4];
   int sweep_count;
   PaxZone zones[PAX_ZONE_CAP];
   PaxLiquidityLevel liquidity[PAX_LEVEL_CAP];
   int zone_count;
   int level_count;
   string explanation;
};

struct PaxIntelligenceSnapshot
{
   string symbol;
   datetime observed_at;
   PaxExecutionDataStatus execution_data;
   int bullish_frames;
   int bearish_frames;
   bool conflict;
   PaxFrameAnalysis frames[5];
};

void PaxSummarizeDirection(PaxIntelligenceSnapshot &view,const bool connected_only)
{
   view.bullish_frames=0;
   view.bearish_frames=0;
   for(int i=0;i<5;i++)
   {
      if(connected_only ? view.frames[i].connected!=CONNECTED_ANALYSIS_READY :
                          view.frames[i].history!=HISTORICAL_ANALYSIS_READY)
         continue;
      if(view.frames[i].external_state==STRUCT_BULLISH) view.bullish_frames++;
      if(view.frames[i].external_state==STRUCT_BEARISH) view.bearish_frames++;
   }
   view.conflict=view.bullish_frames>0 && view.bearish_frames>0;
}

#endif
