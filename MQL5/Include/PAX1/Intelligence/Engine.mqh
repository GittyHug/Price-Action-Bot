#ifndef PAX2_ENGINE
#define PAX2_ENGINE
#include "Candles.mqh"

class CPaxIntelligenceStream
{
private:
   string m_symbol;
   ENUM_TIMEFRAMES m_tf;
   int m_seconds;
   int m_capacity;
   double m_tick;
   int m_session_start;
   int m_session_length;
   PaxIntelRules m_rules;
   string m_rule_key;
   PaxObservation m_bars[];
   PaxIntelEvent m_events[];
   int m_size;
   int m_event_size;
   int m_segment;
   PaxStructure m_structure[2];
   PaxZone m_zones[PAX_ZONE_CAP];
   PaxLiquidityLevel m_levels[PAX_LEVEL_CAP];
   PaxPeriodLevels m_day;
   PaxPeriodLevels m_session;
   PaxObservation m_rejection_seed[2];
   int m_rejection_index[2];
   PaxPivot m_raw_high[2];
   PaxPivot m_raw_low[2];
   PaxIntelEvent m_last_bos;
   PaxIntelEvent m_last_choch;
   PaxIntelEvent m_last_sweep;
   PaxContext m_context;
   long m_updates;

   int Oldest() const { return MathMax(0,m_size-m_capacity); }
   int WindowStart() const { return MathMax(m_segment,Oldest()); }

   void ResetContext()
   {
      ZeroMemory(m_structure);
      ZeroMemory(m_zones);
      ZeroMemory(m_levels);
      ZeroMemory(m_day);
      ZeroMemory(m_session);
      ZeroMemory(m_rejection_seed);
      ZeroMemory(m_rejection_index);
      ZeroMemory(m_raw_high);
      ZeroMemory(m_raw_low);
      ZeroMemory(m_last_bos);
      ZeroMemory(m_last_choch);
      ZeroMemory(m_last_sweep);
      ZeroMemory(m_context);
      m_context.version=PAX_RULE_VERSION;
      m_context.reason="INSUFFICIENT_EVIDENCE";
   }

   void Emit(const PaxIntelKind kind,const PaxScale scale,const int side,const string label,
             const PaxObservation &source,const PaxObservation &trigger,const double level,
             const double measurement,const string reference,const PaxCandleStats &stats,PaxIntelEvent &out)
   {
      out.id=StringFormat("%s|%d:%s|%s|%d|%d|%d|%I64d|%I64d|%s",m_rule_key,
                          StringLen(m_symbol),m_symbol,EnumToString(m_tf),(int)kind,(int)scale,side,
                          (long)source.rates.time,(long)trigger.rates.time,reference);
      out.reference_id=reference;
      out.configuration_version=m_rule_key;
      out.kind=kind;
      out.scale=scale;
      out.side=side;
      out.classification=label;
      out.source=source;
      out.trigger_open=trigger.rates.time;
      out.confirmed_at=trigger.confirmed_at;
      out.warmup_confirmation=trigger.warmup;
      out.level=level;
      out.close_price=trigger.rates.close;
      out.measurement=measurement;
      out.wick=side==1 ? stats.upper : stats.lower;
      out.close_position=stats.close_position;
      out.rejection_strength=side==1 ? MathMin(stats.upper_ratio,1.0-stats.close_position) :
                                      MathMin(stats.lower_ratio,stats.close_position);
      out.trend=m_structure[(int)scale].trend;
      out.regime=m_context.regime;
      m_events[m_event_size % PAX_EVENT_CAP]=out;
      m_event_size++;
   }

   double MeanRange(const int end,const int length)
   {
      const int start=MathMax(WindowStart(),end-length);
      if(end-start<length) return 0;
      double sum=0;
      for(int i=start;i<end;i++)
         sum+=m_bars[i%m_capacity].rates.high-m_bars[i%m_capacity].rates.low;
      return sum/length;
   }

   void AddLevel(const PaxLevelOrigin origin,const int side,const double price,
                 const PaxObservation &source,const PaxObservation &trigger,const string reference)
   {
      int slot=0;
      for(int i=0;i<PAX_LEVEL_CAP;i++)
      {
         if(m_levels[i].eligible_at>0 && !m_levels[i].spent && m_levels[i].origin==origin && m_levels[i].side==side &&
            PaxPriceCompare(m_levels[i].price,price,m_tick,m_rules.equal_ticks)==0)
            return;
         if(m_levels[i].eligible_at==0 || (m_levels[slot].eligible_at>0 && m_levels[i].eligible_index<m_levels[slot].eligible_index))
            slot=i;
      }
      m_levels[slot].id=StringFormat("%d|%d|%I64d|%s",(int)origin,side,(long)source.rates.time,reference);
      m_levels[slot].origin=origin;
      m_levels[slot].side=side;
      m_levels[slot].price=price;
      m_levels[slot].eligible_at=trigger.confirmed_at;
      m_levels[slot].eligible_index=m_size-1;
      m_levels[slot].spent=false;
   }

   void AddZone(const PaxZoneKind kind,const PaxObservation &source,const PaxObservation &trigger,
                const double lower,const double upper,const string reference,const PaxCandleStats &stats,
                const int initial_reactions=0)
   {
      int slot=0;
      for(int i=0;i<PAX_ZONE_CAP;i++)
      {
         if(m_zones[i].created_at>0 && m_zones[i].state!=Z_INVALID && m_zones[i].kind==kind &&
            lower<=m_zones[i].upper && upper>=m_zones[i].lower)
            return;
         if(m_zones[i].created_at==0 || (m_zones[slot].created_at>0 && m_zones[i].eligible_index<m_zones[slot].eligible_index))
            slot=i;
      }
      const bool candidate=kind==Z_DEMAND || kind==Z_SUPPLY;
      PaxIntelEvent created;
      Emit(candidate ? INT_BASE_ZONE : INT_ZONE,SCALE_INTERNAL,kind==Z_SUPPORT || kind==Z_DEMAND ? -1 : 1,
           EnumToString(kind),source,trigger,lower,upper,reference,stats,created);
      m_zones[slot].id=created.id;
      m_zones[slot].kind=kind;
      m_zones[slot].state=Z_FRESH;
      m_zones[slot].source=source;
      m_zones[slot].created_at=trigger.confirmed_at;
      m_zones[slot].eligible_index=m_size-1;
      m_zones[slot].lower=lower;
      m_zones[slot].upper=upper;
      m_zones[slot].reactions=initial_reactions;
      m_zones[slot].last_reaction=initial_reactions>0 ? m_size-1 : -m_rules.reaction_separation;
      m_zones[slot].flips=0;
   }

   void ReactionCandidates(const PaxObservation &bar,const PaxCandleStats &stats,const double mean)
   {
      const double half=MathMax(m_tick,MathCeil(mean*m_rules.zone_range_fraction/m_tick)*m_tick);
      for(int i=0;i<2;i++)
      {
         const bool support=i==0;
         if((stats.flags&(support ? C_BULL_REJECT : C_BEAR_REJECT))==0) continue;
         const double price=support ? bar.rates.low : bar.rates.high;
         const PaxObservation seed=m_rejection_seed[i];
         const double prior=support ? seed.rates.low : seed.rates.high;
         if(seed.rates.time!=0 && MathAbs(price-prior)<=half)
         {
            if(m_size-1-m_rejection_index[i]<m_rules.reaction_separation) continue;
            AddZone(support ? Z_SUPPORT : Z_RESISTANCE,seed,bar,MathMax(m_tick,MathMin(price,prior)-half),
                    MathMax(price,prior)+half,"REACTION_CLUSTER",stats,2);
         }
         m_rejection_seed[i]=bar;
         m_rejection_index[i]=m_size-1;
      }
   }

   void LevelZone(const int side,const double price,const PaxObservation &source,const PaxObservation &trigger,
                  const string reference,const PaxCandleStats &stats,const double mean)
   {
      const double half=MathMax(m_tick,MathCeil(mean*m_rules.zone_range_fraction/m_tick)*m_tick);
      AddZone(side==1 ? Z_RESISTANCE : Z_SUPPORT,source,trigger,
              MathMax(m_tick,price-half),price+half,reference,stats);
   }

   void UpdateZones(const PaxObservation &bar,const PaxCandleStats &stats)
   {
      for(int i=0;i<PAX_ZONE_CAP;i++)
      {
         if(m_zones[i].created_at==0 || m_zones[i].state==Z_INVALID || m_zones[i].eligible_index>=m_size-1)
            continue;
         PaxZone zone=m_zones[i];
         const bool support=zone.kind==Z_SUPPORT || zone.kind==Z_DEMAND;
         const bool through=support ? PaxPriceCompare(bar.rates.close,zone.lower,m_tick,m_rules.break_ticks)<0 :
                                     PaxPriceCompare(bar.rates.close,zone.upper,m_tick,m_rules.break_ticks)>0;
         PaxIntelEvent event;
         if(through)
         {
            if(zone.flips==0 && (zone.kind==Z_SUPPORT || zone.kind==Z_RESISTANCE))
            {
               zone.kind=support ? Z_RESISTANCE : Z_SUPPORT;
               zone.flips++;
               zone.reactions=0;
               zone.last_reaction=m_size-1;
               zone.state=Z_FRESH;
               Emit(INT_ZONE_FLIP,SCALE_INTERNAL,support ? 1 : -1,EnumToString(zone.kind),zone.source,bar,
                    zone.lower,zone.upper,zone.id,stats,event);
            }
            else
            {
               zone.state=Z_INVALID;
               Emit(INT_ZONE_INVALID,SCALE_INTERNAL,support ? -1 : 1,"CLOSED_THROUGH_ZONE",zone.source,bar,
                    zone.lower,zone.upper,zone.id,stats,event);
            }
         }
         else if(bar.rates.low<=zone.upper && bar.rates.high>=zone.lower)
         {
            const bool reacted=support ? bar.rates.close>zone.upper : bar.rates.close<zone.lower;
            zone.state=reacted ? Z_TESTED : Z_PARTIALLY_PENETRATED;
            if(reacted && m_size-1-zone.last_reaction>=m_rules.reaction_separation)
            {
               zone.last_reaction=m_size-1;
               zone.reactions++;
               Emit(INT_ZONE_REACTION,SCALE_INTERNAL,support ? -1 : 1,"SEPARATED_REACTION",zone.source,bar,
                    zone.lower,zone.reactions,zone.id,stats,event);
            }
         }
         m_zones[i]=zone;
      }
   }

   void CheckLiquidity(const PaxObservation &bar,const PaxCandleStats &stats)
   {
      for(int i=0;i<PAX_LEVEL_CAP;i++)
      {
         if(m_levels[i].eligible_at==0 || m_levels[i].spent || m_levels[i].eligible_index>=m_size-1) continue;
         const int side=m_levels[i].side;
         const double level=m_levels[i].price;
         const double extreme=side==1 ? bar.rates.high : bar.rates.low;
         const int penetration=PaxPriceCompare(extreme,level,m_tick,m_rules.break_ticks);
         if(penetration!=side) continue;
         const int finish=PaxPriceCompare(bar.rates.close,level,m_tick);
         if(finish==-side)
         {
            Emit(INT_SWEEP,SCALE_EXTERNAL,side,side==1 ? "BEARISH_SWEEP_CANDIDATE" : "BULLISH_SWEEP_CANDIDATE",
                 bar,bar,level,MathAbs(extreme-level),m_levels[i].id,stats,m_last_sweep);
            m_levels[i].spent=true;
         }
         else if(PaxPriceCompare(bar.rates.close,level,m_tick,m_rules.break_ticks)==side)
            m_levels[i].spent=true;
      }
   }

   bool BreakPivot(PaxPivot &pivot,const PaxObservation &bar,const PaxScale scale,const int side,
                   const PaxCandleStats &stats,const double mean)
   {
      if(pivot.eligible_open==0 || bar.rates.time<=pivot.eligible_open) return false;
      if(PaxPriceCompare(bar.rates.close,pivot.price,m_tick,m_rules.break_ticks)!=side)
      {
         const double extreme=side==1 ? bar.rates.high : bar.rates.low;
         if(!pivot.broken && PaxPriceCompare(extreme,pivot.price,m_tick,m_rules.break_ticks)==side)
         {
            PaxIntelEvent wick_event;
            Emit(INT_WICK,scale,side,"WICK_ONLY",pivot.source,bar,pivot.price,MathAbs(extreme-pivot.price),
                 pivot.id,stats,wick_event);
         }
         if(pivot.broken) pivot.left_broken_side=true;
         return false;
      }
      if(pivot.broken)
      {
         // The first close beyond the level and subsequent closes form one crossing.
         if(pivot.left_broken_side && !pivot.repeat_reported)
         {
            PaxIntelEvent repeat_event;
            Emit(INT_REPEAT_TEST,scale,side,"RECROSS_BROKEN_LEVEL",pivot.source,bar,pivot.price,0,pivot.id,stats,repeat_event);
            pivot.repeat_reported=true;
         }
         return false;
      }
      pivot.broken=true;
      PaxIntelEvent event;
      Emit(INT_BOS,scale,side,(stats.flags&C_DISPLACED)!=0 && stats.direction==side ?
           "STRONG_DISPLACEMENT" : "WEAK_CLOSE",pivot.source,bar,pivot.price,
           MathAbs(bar.rates.close-pivot.price),pivot.id,stats,event);
      if(scale==SCALE_EXTERNAL || m_last_bos.trigger_open<bar.rates.time)
         m_last_bos=event;
      if(scale==SCALE_EXTERNAL)
         LevelZone(-side,pivot.price,pivot.source,bar,pivot.id,stats,mean);
      return true;
   }

   void CheckStructureBreaks(PaxStructure &structure,const PaxScale scale,const PaxObservation &bar,
                             const PaxCandleStats &stats,const double mean)
   {
      BreakPivot(structure.high,bar,scale,1,stats,mean);
      BreakPivot(structure.low,bar,scale,-1,stats,mean);
      PaxIntelEvent event;
      if(structure.trend==STRUCT_TRANSITION)
      {
         if(PaxPriceCompare(bar.rates.close,structure.transition_level.price,m_tick,m_rules.break_ticks)==-structure.transition_side)
         {
            Emit(INT_TRANSITION_FAILED,scale,structure.transition_side,"RECLAIMED_PROTECTED_LEVEL",
                 structure.transition_level.source,bar,structure.transition_level.price,0,
                 structure.transition_level.id,stats,event);
            structure.trend=structure.prior;
            structure.protected_level=structure.trend==STRUCT_BULLISH ? structure.low : structure.high;
            const int protected_side=structure.trend==STRUCT_BULLISH ? -1 : 1;
            if(structure.protected_level.broken ||
               PaxPriceCompare(structure.protected_level.price,bar.rates.close,m_tick)!=protected_side)
               ZeroMemory(structure.protected_level);
         }
         return;
      }
      if(structure.trend!=STRUCT_BULLISH && structure.trend!=STRUCT_BEARISH) return;
      const int side=structure.trend==STRUCT_BULLISH ? -1 : 1;
      if(structure.protected_level.eligible_open==0 || bar.rates.time<=structure.protected_level.eligible_open ||
         PaxPriceCompare(bar.rates.close,structure.protected_level.price,m_tick,m_rules.break_ticks)!=side)
         return;
      if((side==1 && structure.protected_level.id!=structure.high.id) ||
         (side==-1 && structure.protected_level.id!=structure.low.id))
         BreakPivot(structure.protected_level,bar,scale,side,stats,mean);
      structure.prior=structure.trend;
      structure.transition_side=side;
      structure.transition_at=bar.rates.time;
      structure.transition_level=structure.protected_level;
      Emit(INT_CHOCH,scale,side,"PROTECTED_LEVEL_BREACH",structure.protected_level.source,bar,
           structure.protected_level.price,MathAbs(bar.rates.close-structure.protected_level.price),
           structure.protected_level.id,stats,event);
      if(scale==SCALE_EXTERNAL || m_last_choch.trigger_open<bar.rates.time)
         m_last_choch=event;
      structure.trend=STRUCT_TRANSITION;
      ZeroMemory(structure.protected_level);
   }

   void UpdateTrend(PaxStructure &structure,const PaxScale scale,const PaxObservation &bar,const PaxCandleStats &stats)
   {
      if(!structure.high_classified || !structure.low_classified) return;
      const bool up=structure.high_move==1 && structure.low_move==1;
      const bool down=structure.high_move==-1 && structure.low_move==-1;
      if(structure.trend==STRUCT_TRANSITION)
      {
         if(structure.high.eligible_open<=structure.transition_at || structure.low.eligible_open<=structure.transition_at ||
            !((up && structure.transition_side==1) || (down && structure.transition_side==-1)))
            return;
         structure.trend=up ? STRUCT_BULLISH : STRUCT_BEARISH;
         structure.protected_level=up ? structure.low : structure.high;
         PaxIntelEvent event;
         Emit(INT_TRANSITION_CONFIRMED,scale,structure.transition_side,"TWO_POST_CHOCH_LEGS",
              structure.transition_level.source,bar,structure.transition_level.price,0,
              structure.transition_level.id,stats,event);
         return;
      }
      if(structure.trend==STRUCT_UNKNOWN || structure.trend==STRUCT_RANGING)
      {
         structure.trend=up ? STRUCT_BULLISH : (down ? STRUCT_BEARISH : STRUCT_RANGING);
         if(up || down) structure.protected_level=up ? structure.low : structure.high;
         return;
      }
      if(structure.trend==STRUCT_BULLISH && !structure.low.broken &&
         (structure.protected_level.eligible_open==0 || PaxPriceCompare(structure.low.price,structure.protected_level.price,m_tick,m_rules.equal_ticks)>0))
         structure.protected_level=structure.low;
      if(structure.trend==STRUCT_BEARISH && !structure.high.broken &&
         (structure.protected_level.eligible_open==0 || PaxPriceCompare(structure.high.price,structure.protected_level.price,m_tick,m_rules.equal_ticks)<0))
         structure.protected_level=structure.high;
   }

   void Promote(PaxStructure &structure,const PaxPivot &pivot,const PaxScale scale,const int side,
                const PaxObservation &bar,const PaxCandleStats &stats,const double mean)
   {
      PaxPivot prior;
      if(side==1) prior=structure.high;
      else prior=structure.low;
      const int comparison=prior.eligible_open==0 ? 0 : PaxPriceCompare(pivot.price,prior.price,m_tick,m_rules.equal_ticks);
      const bool consecutive=structure.last_side==side;
      if(consecutive && comparison!=side) return;
      if(side==1)
      {
         structure.high=pivot;
         structure.high_move=comparison;
         structure.high_classified=prior.eligible_open>0;
      }
      else
      {
         structure.low=pivot;
         structure.low_move=comparison;
         structure.low_classified=prior.eligible_open>0;
      }
      structure.last_side=side;
      if(prior.eligible_open>0)
      {
         const string label=side==1 ? (comparison>0 ? "HH" : (comparison<0 ? "LH" : "EH")) :
                                      (comparison>0 ? "HL" : (comparison<0 ? "LL" : "EL"));
         PaxIntelEvent event;
         Emit(INT_PROGRESSION,scale,side,label,pivot.source,bar,pivot.price,prior.price,prior.id,stats,event);
         if(comparison==0 && scale==SCALE_EXTERNAL)
            AddLevel(LEVEL_EQUAL,side,pivot.price,pivot.source,bar,pivot.id);
      }
      UpdateTrend(structure,scale,bar,stats);
      if(scale==SCALE_EXTERNAL)
      {
         LevelZone(side,pivot.price,pivot.source,bar,pivot.id,stats,mean);
         if(structure.trend==STRUCT_RANGING)
            AddLevel(LEVEL_RANGE,side,pivot.price,pivot.source,bar,pivot.id);
      }
   }

   void FindPivots(const PaxScale scale,const PaxObservation &bar,const PaxCandleStats &stats,const double mean)
   {
      const int multiplier=scale==SCALE_INTERNAL ? 1 : m_rules.external_multiplier;
      const int left=m_rules.left*multiplier;
      const int right=m_rules.right*multiplier;
      const int index=m_size-1-right;
      if(index-left<WindowStart()) return;
      const PaxObservation pivot=m_bars[index%m_capacity];
      bool high=true;
      bool low=true;
      double neighbor_high=0;
      double neighbor_low=DBL_MAX;
      for(int i=index-left;i<=index+right;i++)
      {
         if(i==index) continue;
         const MqlRates other=m_bars[i%m_capacity].rates;
         neighbor_high=MathMax(neighbor_high,other.high);
         neighbor_low=MathMin(neighbor_low,other.low);
         if(PaxPriceCompare(pivot.rates.high,other.high,m_tick,m_rules.equal_ticks)<=0) high=false;
         if(PaxPriceCompare(pivot.rates.low,other.low,m_tick,m_rules.equal_ticks)>=0) low=false;
      }
      for(int side=-1;side<=1;side+=2)
      {
         if((side==1 && !high) || (side==-1 && !low)) continue;
         PaxPivot confirmed={};
         PaxIntelEvent record;
         confirmed.price=side==1 ? pivot.rates.high : pivot.rates.low;
         const double prominence=side==1 ? confirmed.price-neighbor_high : neighbor_low-confirmed.price;
         Emit(INT_SWING,scale,side,high && low ? "AMBIGUOUS_OUTSIDE" : (side==1 ? "SWING_HIGH" : "SWING_LOW"),
              pivot,bar,confirmed.price,m_rules.prominence ? PaxRatio(prominence,mean) : 0,"",stats,record);
         confirmed.id=record.id;
         confirmed.source=pivot;
         confirmed.eligible_open=bar.rates.time;
         confirmed.eligible_at=bar.confirmed_at;
         if(side==1) m_raw_high[(int)scale]=confirmed;
         else m_raw_low[(int)scale]=confirmed;
         if(!(high && low))
         {
            Promote(m_structure[(int)scale],confirmed,scale,side,bar,stats,mean);
            if(scale==SCALE_EXTERNAL) AddLevel(LEVEL_SWING,side,confirmed.price,pivot,bar,confirmed.id);
         }
      }
   }

   void PeriodLevels(PaxPeriodLevels &period,const datetime start,const datetime end,const PaxLevelOrigin origin,
                     const PaxObservation &bar,const PaxCandleStats &stats,const double mean)
   {
      const int length=origin==LEVEL_DAY ? 86400 : m_session_length;
      if(period.start_at>0 && (period.start_at!=start || bar.rates.time>=period.start_at+length))
      {
         // A period is usable only when its first and last time slots were covered.
         const int prior_index=m_size-2;
         if(prior_index>=WindowStart() && m_bars[prior_index%m_capacity].nominal_close==period.start_at+length)
         {
            AddLevel(origin,1,period.high_source.rates.high,period.high_source,bar,"PERIOD_HIGH");
            AddLevel(origin,-1,period.low_source.rates.low,period.low_source,bar,"PERIOD_LOW");
            LevelZone(1,period.high_source.rates.high,period.high_source,bar,"PERIOD_HIGH",stats,mean);
            LevelZone(-1,period.low_source.rates.low,period.low_source,bar,"PERIOD_LOW",stats,mean);
         }
         ZeroMemory(period);
      }
      if(bar.rates.time==start && bar.nominal_close<=end)
      {
         period.start_at=start;
         period.high_source=bar;
         period.low_source=bar;
      }
      if(period.start_at!=start || bar.rates.time>=end || bar.nominal_close>end) return;
      if(bar.rates.high>period.high_source.rates.high) period.high_source=bar;
      if(bar.rates.low<period.low_source.rates.low) period.low_source=bar;
   }

   void CheckBase(const PaxObservation &bar,const PaxCandleStats &stats,const double mean)
   {
      if(m_size-3<WindowStart() || (stats.flags&C_DISPLACED)==0 || stats.direction==0 || mean<=0)
         return;
      const PaxObservation first=m_bars[(m_size-3)%m_capacity];
      const PaxObservation second=m_bars[(m_size-2)%m_capacity];
      const double low=MathMin(first.rates.low,second.rates.low);
      const double high=MathMax(first.rates.high,second.rates.high);
      if(high-low>mean || MathMin(first.rates.high,second.rates.high)<MathMax(first.rates.low,second.rates.low))
         return;
      bool structural=false;
      const double edge=stats.direction==1 ? high : low;
      if(m_last_bos.trigger_open==bar.rates.time && m_last_bos.side==stats.direction)
         structural=true;
      for(int i=0;i<PAX_ZONE_CAP && !structural;i++)
         if(m_zones[i].created_at>0 && m_zones[i].eligible_index<m_size-1 &&
            m_zones[i].state!=Z_INVALID && m_zones[i].reactions>0 &&
            low<=m_zones[i].upper && high>=m_zones[i].lower)
            structural=true;
      if(structural && PaxPriceCompare(bar.rates.close,edge,m_tick,m_rules.break_ticks)==stats.direction)
         AddZone(stats.direction==1 ? Z_DEMAND : Z_SUPPLY,first,bar,low,high,
                 IntegerToString((long)second.rates.time),stats);
   }

   void Assess(const PaxCandleStats &stats,const double mean)
   {
      ZeroMemory(m_context);
      m_context.mean_range=mean;
      m_context.normalized_range=stats.relative_range;
      const int end=m_size-1;
      const int start=MathMax(WindowStart(),end-m_rules.volatility_bars);
      double path=0;
      double overlap=0;
      int compressed=0;
      for(int i=start+1;i<=end;i++)
      {
         const MqlRates a=m_bars[(i-1)%m_capacity].rates;
         const MqlRates b=m_bars[i%m_capacity].rates;
         path+=MathAbs(a.close-b.close);
         const double prior_mean=MeanRange(i,m_rules.volatility_bars);
         PaxCandleStats measures;
         PaxMeasureCandle(b,a,true,prior_mean,m_tick,measures);
         overlap+=measures.overlap;
         if((measures.flags&C_DISPLACED)!=0) m_context.displacement_count++;
         if((measures.flags&C_COMPRESSED)!=0) compressed++;
      }
      m_context.efficiency=PaxRatio(MathAbs(m_bars[end%m_capacity].rates.close-m_bars[start%m_capacity].rates.close),path);
      m_context.overlap=PaxRatio(overlap,end-start);
      m_context.compression=PaxRatio(compressed,end-start);
      for(int i=0;i<PAX_ZONE_CAP;i++)
         if(m_zones[i].created_at>0 && m_zones[i].state!=Z_INVALID &&
            (m_zones[i].kind==Z_SUPPORT || m_zones[i].kind==Z_RESISTANCE))
            m_context.boundary_reactions+=m_zones[i].reactions;
      PaxClassifyContext(m_structure[1].trend,end-WindowStart()+1>=PaxWarmup(m_rules),m_context);
      m_context.version=m_rule_key;
   }

   void Append(const PaxObservation &bar,const PaxGap gap)
   {
      const int index=m_size;
      m_bars[index%m_capacity]=bar;
      m_size++;
      PaxCandleStats stats={};
      if(gap!=GAP_NONE)
      {
         PaxIntelEvent event;
         Emit(INT_GAP,SCALE_EXTERNAL,0,EnumToString(gap),bar,bar,0,0,"",stats,event);
         if(gap!=GAP_DECLARED_CLOSURE)
         {
            ResetContext();
            m_segment=index;
         }
      }
      const bool has_previous=index>WindowStart();
      MqlRates previous={};
      if(has_previous) previous=m_bars[(index-1)%m_capacity].rates;
      const double mean=MeanRange(index,m_rules.volatility_bars);
      PaxMeasureCandle(bar.rates,previous,has_previous,mean,m_tick,stats);
      UpdateZones(bar,stats);
      ReactionCandidates(bar,stats,mean);
      CheckLiquidity(bar,stats);
      CheckStructureBreaks(m_structure[0],SCALE_INTERNAL,bar,stats,mean);
      CheckStructureBreaks(m_structure[1],SCALE_EXTERNAL,bar,stats,mean);
      FindPivots(SCALE_INTERNAL,bar,stats,mean);
      FindPivots(SCALE_EXTERNAL,bar,stats,mean);
      CheckBase(bar,stats,mean);
      const datetime day=(datetime)(((long)bar.rates.time/86400)*86400);
      PeriodLevels(m_day,day,day+86400,LEVEL_DAY,bar,stats,mean);
      if(m_session_length>0 && m_session_length<86400)
      {
         const datetime start=bar.rates.time>=day+m_session_start ? day+m_session_start : day+m_session_start-86400;
         PeriodLevels(m_session,start,start+m_session_length,LEVEL_SESSION,bar,stats,mean);
      }
      Assess(stats,mean);
      if(stats.flags!=0)
      {
         PaxIntelEvent event;
         Emit(INT_CANDLE,SCALE_INTERNAL,0,"CANDLE_FLAGS",bar,bar,bar.rates.close,stats.flags,"",stats,event);
      }
      m_updates++;
   }

   bool SamePrices(const PaxObservation &a,const PaxObservation &b)
   {
      return a.rates.open==b.rates.open && a.rates.high==b.rates.high && a.rates.low==b.rates.low &&
             a.rates.close==b.rates.close && a.nominal_close==b.nominal_close;
   }

public:
   CPaxIntelligenceStream() { m_size=0; m_event_size=0; m_capacity=0; m_updates=0; }

   bool Configure(const string symbol,const ENUM_TIMEFRAMES timeframe,const int capacity,const double tick,
                  const PaxIntelRules &rules,const int session_start=0,const int session_length=0)
   {
      if(symbol=="" || PeriodSeconds(timeframe)<=0 || !PaxPositive(tick) || !PaxIntelRulesValid(rules) ||
         capacity<PaxWarmup(rules)+rules.volatility_bars || capacity>5000 ||
         session_start<0 || session_start>=86400 || session_length<0 || session_length>86400)
         return false;
      if(ArrayResize(m_bars,capacity)!=capacity || ArrayResize(m_events,PAX_EVENT_CAP)!=PAX_EVENT_CAP) return false;
      m_symbol=symbol;
      m_tf=timeframe;
      m_seconds=PeriodSeconds(timeframe);
      m_capacity=capacity;
      m_tick=tick;
      m_rules=rules;
      m_rule_key=StringFormat("%s:%d.%d.%d.%d.%d.%d.%d.%.12g.%d.%.12g.%d.%d",PAX_RULE_VERSION,
                              rules.left,rules.right,rules.external_multiplier,rules.equal_ticks,rules.break_ticks,
                              rules.volatility_bars,rules.reaction_separation,rules.zone_range_fraction,
                              (int)rules.prominence,tick,session_start,session_length);
      m_session_start=session_start;
      m_session_length=session_length;
      m_size=0;
      m_event_size=0;
      m_segment=0;
      m_updates=0;
      ResetContext();
      return true;
   }

   datetime Watermark() const { return m_size>0 ? m_bars[(m_size-1)%m_capacity].rates.time : 0; }
   int BarsProcessed() const { return m_size; }
   int EventsStored() const { return MathMin(m_event_size,PAX_EVENT_CAP); }
   long Updates() const { return m_updates; }
   bool ReadEvent(const int index,PaxIntelEvent &event) const
   {
      const int available=EventsStored();
      if(index<0 || index>=available) return false;
      event=m_events[(m_event_size-available+index)%PAX_EVENT_CAP];
      return true;
   }

   // Validate an entire new batch and its overlap before committing any bar.
   string Apply(const PaxObservation &batch[],const PaxCalendarWindow &calendar[])
   {
      const int count=ArraySize(batch);
      if(m_capacity<=0) return "STREAM_UNCONFIGURED";
      if(count==0 || count>m_capacity) return "HISTORY_BATCH_SIZE";
      const datetime last=Watermark();
      datetime previous_open=0;
      datetime previous_close=0;
      datetime previous_observed=0;
      int overlap_at=Oldest();
      int first_new=count;
      for(int i=0;i<count;i++)
      {
         const PaxObservation bar=batch[i];
         if(bar.symbol!=m_symbol || bar.timeframe!=m_tf) return "WRONG_STREAM";
         if(!PaxBarValid(bar.rates)) return "INVALID_OHLC";
         if(bar.nominal_close!=bar.rates.time+m_seconds ||
            bar.confirmed_at<bar.nominal_close || bar.observed_at!=bar.confirmed_at)
            return "FORMING_OR_INVALID_CLOCK";
         if(i>0)
         {
            if(bar.rates.time==previous_open) return "DUPLICATE_TIMESTAMP";
            if(bar.rates.time<previous_close || bar.observed_at<previous_observed) return "TIMESTAMP_REGRESSION";
         }
         previous_open=bar.rates.time;
         previous_close=bar.nominal_close;
         previous_observed=bar.observed_at;
         if(bar.rates.time>last)
         {
            if(first_new==count) first_new=i;
            continue;
         }
         if(bar.rates.time<m_bars[Oldest()%m_capacity].rates.time) return "OUTSIDE_RETAINED_HISTORY";
         while(overlap_at<m_size && m_bars[overlap_at%m_capacity].rates.time<bar.rates.time)
         {
            if(i>0) return "HISTORY_REVISION";
            overlap_at++;
         }
         if(overlap_at>=m_size || m_bars[overlap_at%m_capacity].rates.time!=bar.rates.time ||
            !SamePrices(m_bars[overlap_at%m_capacity],bar))
            return "HISTORY_REVISION";
         overlap_at++;
      }
      if(first_new==count) return "";
      if(m_size>0 && ((first_new>0 && overlap_at<m_size) ||
         batch[first_new].rates.time<m_bars[(m_size-1)%m_capacity].nominal_close ||
         batch[first_new].observed_at<m_bars[(m_size-1)%m_capacity].observed_at))
         return "TIMESTAMP_REGRESSION";
      for(int i=first_new;i<count;i++)
      {
         PaxGap gap=GAP_NONE;
         if(m_size>0)
            gap=PaxClassifyGap(m_bars[(m_size-1)%m_capacity].nominal_close,batch[i].rates.time,calendar);
         Append(batch[i],gap);
      }
      return "";
   }

   void Snapshot(const bool connected,PaxFrameAnalysis &view) const
   {
      ZeroMemory(view);
      view.timeframe=m_tf;
      view.history=m_size==0 ? HISTORY_EMPTY : (m_size>=PaxWarmup(m_rules) ? HISTORICAL_ANALYSIS_READY : HISTORY_WARMING);
      view.connected=connected && view.history==HISTORICAL_ANALYSIS_READY ?
                     CONNECTED_ANALYSIS_READY : CONNECTED_ANALYSIS_UNAVAILABLE;
      view.internal_state=m_structure[0].trend;
      view.external_state=m_structure[1].trend;
      view.context=m_context;
      view.processed_open=Watermark();
      if(m_size>0) view.observed_at=m_bars[(m_size-1)%m_capacity].observed_at;
      view.last_high=m_raw_high[1].eligible_open>0 ? m_raw_high[1] : m_raw_high[0];
      view.last_low=m_raw_low[1].eligible_open>0 ? m_raw_low[1] : m_raw_low[0];
      view.protected_level=m_structure[1].protected_level;
      view.last_bos=m_last_bos;
      view.last_choch=m_last_choch;
      view.last_sweep=m_last_sweep;
      for(int i=m_event_size-1;i>=MathMax(0,m_event_size-PAX_EVENT_CAP) && view.sweep_count<4;i--)
      {
         const PaxIntelEvent event=m_events[i%PAX_EVENT_CAP];
         if(event.kind==INT_SWEEP) view.recent_sweeps[view.sweep_count++]=event;
      }
      for(int i=0;i<PAX_ZONE_CAP;i++)
         if(m_zones[i].created_at>0 && m_zones[i].state!=Z_INVALID)
         {
            PaxZone active=m_zones[i];
            active.age_bars=m_size-1-active.eligible_index;
            active.age_seconds=(long)(view.observed_at-active.created_at);
            view.zones[view.zone_count++]=active;
         }
      for(int i=0;i<PAX_LEVEL_CAP;i++)
         if(m_levels[i].eligible_at>0 && !m_levels[i].spent)
            view.liquidity[view.level_count++]=m_levels[i];
      const string tf=EnumToString(m_tf);
      view.explanation=tf+" insufficient confirmed structure.";
      if(view.external_state==STRUCT_BULLISH) view.explanation=tf+" bullish external structure.";
      if(view.external_state==STRUCT_BEARISH) view.explanation=tf+" bearish external structure.";
      if(view.external_state==STRUCT_RANGING) view.explanation=tf+" external structure is ranging.";
      if(view.external_state==STRUCT_TRANSITION) view.explanation=tf+" protected level broke; transition evidence is pending.";
      if(view.last_sweep.trigger_open>0 && view.last_sweep.trigger_open==view.processed_open)
         view.explanation+=" Latest candle: "+view.last_sweep.classification+".";
   }
};

#endif
