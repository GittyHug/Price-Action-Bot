#ifndef PAX2_CANDLES
#define PAX2_CANDLES
#include "Types.mqh"

int PaxPriceCompare(const double a,const double b,const double tick,const int tolerance=0)
{
   const double units=MathRound(a/tick)-MathRound(b/tick);
   if(units>tolerance) return 1;
   if(units<-tolerance) return -1;
   return 0;
}

double PaxRatio(const double numerator,const double denominator)
{
   return denominator>0.0 ? numerator/denominator : 0.0;
}

void PaxMeasureCandle(const MqlRates &bar,const MqlRates &previous,const bool has_previous,
                      const double baseline,const double tick,PaxCandleStats &stats)
{
   ZeroMemory(stats);
   const double top=MathMax(bar.open,bar.close);
   const double bottom=MathMin(bar.open,bar.close);
   stats.range=bar.high-bar.low;
   stats.body=top-bottom;
   stats.upper=bar.high-top;
   stats.lower=bottom-bar.low;
   stats.direction=PaxPriceCompare(bar.close,bar.open,tick);
   stats.body_ratio=PaxRatio(stats.body,stats.range);
   stats.upper_ratio=PaxRatio(stats.upper,stats.range);
   stats.lower_ratio=PaxRatio(stats.lower,stats.range);
   stats.close_position=stats.range>0 ? (bar.close-bar.low)/stats.range : 0.5;
   stats.relative_range=PaxRatio(stats.range,baseline);
   if(stats.lower_ratio>=0.5 && stats.close_position>=0.65) stats.flags|=C_BULL_REJECT;
   if(stats.upper_ratio>=0.5 && stats.close_position<=0.35) stats.flags|=C_BEAR_REJECT;
   if(stats.body_ratio<=0.20) stats.flags|=C_INDECISION;
   if(baseline>0 && stats.relative_range<=0.65) stats.flags|=C_COMPRESSED;
   if(stats.relative_range>=1.5 && stats.body_ratio>=0.60) stats.flags|=C_DISPLACED;
   if(!has_previous) return;

   const double prior_range=previous.high-previous.low;
   const double common=MathMax(0.0,MathMin(bar.high,previous.high)-MathMax(bar.low,previous.low));
   stats.overlap=PaxRatio(common,MathMin(stats.range,prior_range));
   const int hi=PaxPriceCompare(bar.high,previous.high,tick);
   const int lo=PaxPriceCompare(bar.low,previous.low,tick);
   if(hi<=0 && lo>=0 && (hi<0 || lo>0)) stats.flags|=C_INSIDE;
   if(hi>0 && lo<0) stats.flags|=C_OUTSIDE;
   const int prior_direction=PaxPriceCompare(previous.close,previous.open,tick);
   const double prior_body=MathAbs(previous.close-previous.open);
   const bool covers=PaxPriceCompare(top,MathMax(previous.open,previous.close),tick)>=0 &&
                     PaxPriceCompare(bottom,MathMin(previous.open,previous.close),tick)<=0 &&
                     PaxPriceCompare(stats.body,prior_body,tick)>0;
   if(covers && stats.direction==1 && prior_direction==-1) stats.flags|=C_BULL_ENGULF;
   if(covers && stats.direction==-1 && prior_direction==1) stats.flags|=C_BEAR_ENGULF;
   if(stats.direction!=0 && stats.direction==prior_direction && prior_body>0 &&
      stats.body<=prior_body*0.5 && stats.overlap>=0.5) stats.flags|=C_MOMENTUM_LOSS;
}

void PaxClassifyContext(const PaxTrend trend,const bool enough,PaxContext &context)
{
   const PaxRegimeThresholds thresholds={0.65,1.50,0.35,0.55,0.45,0.45,0.25,2};
   context.thresholds=thresholds;
   context.version=PAX_RULE_VERSION;
   context.volatility=VOLATILITY_UNKNOWN;
   context.regime=REGIME_UNKNOWN;
   context.reason="INSUFFICIENT_EVIDENCE";
   if(!enough) return;
   if(context.mean_range>0)
   {
      context.volatility=VOLATILITY_NORMAL;
      if(context.normalized_range<thresholds.volatility_low) context.volatility=VOLATILITY_LOW;
      if(context.normalized_range>thresholds.volatility_high) context.volatility=VOLATILITY_HIGH;
   }
   if(trend==STRUCT_TRANSITION)
   {
      context.regime=REGIME_TRANSITION;
      context.reason="PROTECTED_LEVEL_BREACH";
      return;
   }
   if((trend==STRUCT_BULLISH || trend==STRUCT_BEARISH) &&
      context.efficiency>=thresholds.trend_min_efficiency &&
      (context.displacement_count>0 || context.overlap<thresholds.trend_max_overlap))
   {
      context.regime=trend==STRUCT_BULLISH ? REGIME_TREND_UP : REGIME_TREND_DOWN;
      context.reason="STRUCTURE_AND_DIRECTIONAL_EFFICIENCY";
      return;
   }
   if(trend==STRUCT_RANGING && context.efficiency<=thresholds.range_max_efficiency &&
      (context.overlap>=thresholds.range_min_overlap || context.compression>=thresholds.range_min_compression) &&
      context.boundary_reactions>=thresholds.range_min_reactions)
   {
      context.regime=REGIME_RANGE;
      context.reason="RANGE_STRUCTURE_AND_REACTIONS";
   }
}
#endif
