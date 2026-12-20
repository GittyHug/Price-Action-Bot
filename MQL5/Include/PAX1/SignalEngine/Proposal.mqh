#ifndef PAX1_PROPOSAL
#define PAX1_PROPOSAL
#include "../MarketRegime/Classifier.mqh"

enum PaxStrategyId
{
   S01_TREND_PULLBACK, S02_BREAKOUT_RETEST, S03_LIQUIDITY_SWEEP_REVERSAL,
   S04_RANGE_REJECTION, S05_MARKET_STRUCTURE_REVERSAL, S06_MOMENTUM_CONTINUATION
};
enum PaxDirection { PAX_LONG, PAX_SHORT };
enum PaxEntryModel { ENTRY_MARKET, ENTRY_LIMIT, ENTRY_STOP };

struct TradeProposal
{
   PaxStrategyId strategy_id;
   string strategy_version;
   string symbol;
   PaxDirection direction;
   datetime detected_at;
   datetime confirmed_at;
   PaxRegime regime;
   PaxEntryModel entry_model;
   double entry;
   double structural_stop;
   double take_profit;
   string invalidation_conditions;
   double expected_reward_to_risk;
   datetime expires_at;
   string expiration_conditions;
   PaxEvidence evidence[];
   string reason_codes[];
   string setup_id;
};

string PaxSetupId(const PaxStrategyId strategy,const string version,const string symbol,
                  const ENUM_TIMEFRAMES timeframe,const datetime anchor,
                  const PaxDirection direction,const string pattern_key)
{
   return StringFormat("1|%s|%d:%s|%d:%s|%s|%I64d|%s|%d:%s",
                       EnumToString(strategy),StringLen(version),version,StringLen(symbol),symbol,
                       EnumToString(timeframe),(long)anchor,EnumToString(direction),
                       StringLen(pattern_key),pattern_key);
}

#endif
