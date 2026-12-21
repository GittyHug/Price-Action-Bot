#property description "PA-X1 deterministic native analytical qualification"

#include "../Include/PAX1/Intelligence/TerminalHistory.mqh"
#include "../Include/PAX1/Intelligence/Renderer.mqh"

int result_file=INVALID_HANDLE;
int native_pass=0;
int native_fail=0;

void Line(const string message)
{
   Print(message);
   if(result_file!=INVALID_HANDLE)
   {
      FileWrite(result_file,message);
      FileFlush(result_file);
   }
}

void Expect(const bool passed,const string label)
{
   if(passed) native_pass++;
   else native_fail++;
   Line("PAX2_ASSERT,"+(passed ? "PASS" : "FAIL")+","+label);
}

void Fixture(const int &anchors[],const int stride,const ENUM_TIMEFRAMES tf,PaxObservation &bars[])
{
   const int count=(ArraySize(anchors)-1)*stride+1;
   ArrayResize(bars,count);
   for(int i=0;i<count;i++)
   {
      const int leg=MathMin(i/stride,ArraySize(anchors)-2);
      const double delta=(double)(anchors[leg+1]-anchors[leg]);
      const double price=MathRound(anchors[leg]+delta*(i-leg*stride)/stride);
      const double open=price-(delta>0 ? 1 : (delta<0 ? -1 : 0));
      bars[i].symbol="EURUSD";
      bars[i].timeframe=tf;
      bars[i].rates.time=D'2024.02.01 00:00:00'+i*PeriodSeconds(tf);
      bars[i].rates.open=open;
      bars[i].rates.high=price+2;
      bars[i].rates.low=price-2;
      bars[i].rates.close=price;
      bars[i].nominal_close=bars[i].rates.time+PeriodSeconds(tf);
      bars[i].observed_at=bars[i].nominal_close;
      bars[i].confirmed_at=bars[i].observed_at;
      bars[i].provenance=SOURCE_FIXTURE;
      bars[i].warmup=false;
   }
}

void Reprice(PaxObservation &bar,const double open,const double high,const double low,const double close)
{
   bar.rates.open=open;
   bar.rates.high=high;
   bar.rates.low=low;
   bar.rates.close=close;
}

void Delay(PaxObservation &bar,const int seconds)
{
   bar.rates.time+=seconds;
   bar.nominal_close+=seconds;
   bar.observed_at+=seconds;
   bar.confirmed_at+=seconds;
}

bool Find(CPaxIntelligenceStream &engine,const PaxIntelKind kind,const PaxScale scale,const int side,
          const string label,PaxIntelEvent &event,const double at_level=0)
{
   for(int i=0;i<engine.EventsStored();i++)
   {
      if(!engine.ReadEvent(i,event)) return false;
      if(event.kind==kind && event.scale==scale && event.side==side &&
         (label=="" || event.classification==label) && (at_level==0 || event.level==at_level)) return true;
   }
   ZeroMemory(event);
   return false;
}

int Count(CPaxIntelligenceStream &engine,const PaxIntelKind kind,const PaxScale scale,const double at_level)
{
   int count=0;
   for(int i=0;i<engine.EventsStored();i++)
   {
      PaxIntelEvent event;
      if(engine.ReadEvent(i,event) && event.kind==kind && event.scale==scale && event.level==at_level)
         count++;
   }
   return count;
}

void TraceStructure(CPaxIntelligenceStream &engine,const string label)
{
   for(int i=0;i<engine.EventsStored();i++)
   {
      PaxIntelEvent trace;
      if(!engine.ReadEvent(i,trace) || trace.scale!=SCALE_EXTERNAL ||
         (trace.kind!=INT_PROGRESSION && trace.kind!=INT_CHOCH &&
          trace.kind!=INT_TRANSITION_CONFIRMED && trace.kind!=INT_TRANSITION_FAILED)) continue;
      Line(StringFormat("PAX2_TRACE,%s,%s,%s,at=%s,level=%g",label,trace.classification,
                        EnumToString(trace.trend),TimeToString(trace.trigger_open,TIME_DATE|TIME_MINUTES),trace.level));
   }
}

string Fingerprint(const PaxIntelEvent &event)
{
   return StringFormat("%s|%s|%s|%I64d|%I64d|%I64d|%I64d|%I64d|%I64d|%.12g|%.12g|%.12g|%.12g|%.12g|%.12g|%d|%d|%d|%d",
      event.id,event.reference_id,event.classification,(long)event.source.rates.time,(long)event.trigger_open,
      (long)event.source.nominal_close,(long)event.source.observed_at,(long)event.source.confirmed_at,
      (long)event.confirmed_at,event.level,event.close_price,event.measurement,event.wick,event.close_position,
      event.rejection_strength,(int)event.trend,(int)event.regime,(int)event.source.provenance,(int)event.warmup_confirmation);
}

// Compare the entire event sequence and guard already-issued records after every append.
void Replay(const string name,const PaxObservation &rows[],const PaxCalendarWindow &calendar[],
            const PaxIntelRules &rules,const bool valid=true,const string replay_expected="")
{
   CPaxIntelligenceStream full;
   CPaxIntelligenceStream stream;
   const int depth=ArraySize(rows)+128;
   bool configured=full.Configure("EURUSD",rows[0].timeframe,depth,1,rules) &&
                   stream.Configure("EURUSD",rows[0].timeframe,depth,1,rules);
   if(!configured)
   {
      Expect(false,name+" configure");
      return;
   }
   const string batch_issue=full.Apply(rows,calendar);
   string prior[];
   bool prefix=true;
   string first_issue="";
   for(int i=0;i<ArraySize(rows);i++)
   {
      PaxObservation single[1];
      single[0]=rows[i];
      const string issue=stream.Apply(single,calendar);
      if(issue!="") { first_issue=issue; break; }
      for(int j=0;j<ArraySize(prior);j++)
      {
         PaxIntelEvent event;
         if(!stream.ReadEvent(j,event) || Fingerprint(event)!=prior[j]) prefix=false;
      }
      const int old_count=ArraySize(prior);
      ArrayResize(prior,stream.EventsStored());
      for(int j=old_count;j<ArraySize(prior);j++)
      {
         PaxIntelEvent event;
         stream.ReadEvent(j,event);
         prior[j]=Fingerprint(event);
         if(event.confirmed_at<event.source.nominal_close || event.confirmed_at>rows[i].confirmed_at)
            prefix=false;
      }
   }
   if(!valid)
   {
      const string expected=replay_expected=="" ? batch_issue : replay_expected;
      Expect(batch_issue!="" && expected==first_issue && full.Watermark()==0,name+" invalid batch atomic and replay rejects");
      Expect(prefix,name+" prior confirmed prefix invariant");
      return;
   }

   bool equal=batch_issue=="" && first_issue=="" && stream.Watermark()==full.Watermark() &&
              full.EventsStored()==ArraySize(prior);
   for(int j=0;j<full.EventsStored() && equal;j++)
   {
      PaxIntelEvent event;
      full.ReadEvent(j,event);
      equal=Fingerprint(event)==prior[j];
   }
   PaxFrameAnalysis left,right;
   full.Snapshot(false,left);
   stream.Snapshot(false,right);
   equal=equal && left.external_state==right.external_state && left.internal_state==right.internal_state &&
         left.context.regime==right.context.regime && left.context.efficiency==right.context.efficiency &&
         left.zone_count==right.zone_count && left.level_count==right.level_count;
   Expect(equal,name+" full and sequential event equality");
   Expect(prefix,name+" every historical event prefix invariant");
}

void CandleChecks()
{
   MqlRates a={};
   MqlRates b={};
   a.open=110; a.close=104; a.low=102; a.high=111;
   b.open=103; b.close=112; b.high=113; b.low=96;
   PaxCandleStats out;
   PaxMeasureCandle(b,a,true,10,1,out);
   Expect(out.range==17 && out.body==9 && out.upper==1 && out.lower==7 &&
          MathAbs(out.close_position-16.0/17.0)<1e-10,"candle exact range, body, wicks and closing position");
   Expect((out.flags&C_BULL_ENGULF)!=0 && (out.flags&C_OUTSIDE)!=0,"bullish engulfing and outside flags");
   PaxMeasureCandle(a,b,true,10,1,out);
   Expect((out.flags&C_INSIDE)!=0,"inside bar flag");
   b.open=112; b.close=100; b.low=99; b.high=130;
   a.open=102; a.close=108; a.low=101; a.high=109;
   PaxMeasureCandle(b,a,true,12,1,out);
   Expect((out.flags&C_BEAR_ENGULF)!=0 && (out.flags&C_BEAR_REJECT)!=0,"bearish engulfing and upper rejection");
   b.open=102; b.close=103; b.low=90; b.high=104;
   PaxMeasureCandle(b,a,true,30,1,out);
   Expect((out.flags&C_BULL_REJECT)!=0 && (out.flags&C_COMPRESSED)!=0,"lower rejection and prior-normalized compression");
   b.open=101; b.close=121; b.low=100; b.high=122;
   PaxMeasureCandle(b,a,true,10,1,out);
   Expect((out.flags&C_DISPLACED)!=0 && out.relative_range==2.2,"body-based displacement");
   b.open=104; b.close=106; b.low=103; b.high=107;
   PaxMeasureCandle(b,a,true,12,1,out);
   Expect((out.flags&C_MOMENTUM_LOSS)!=0 && out.overlap==1.0,"same-side momentum deterioration and overlap");
   b.open=100; b.close=100; b.low=100; b.high=100;
   PaxMeasureCandle(b,a,true,10,1,out);
   Expect(out.range==0 && out.body_ratio==0 && out.close_position==0.5 && (out.flags&C_INDECISION)!=0,
          "zero-range has finite neutral position and indecision");
   Expect(PaxPriceCompare(100.49,100.1,1)==0 && PaxPriceCompare(101,100,1,1)==0 &&
          PaxPriceCompare(102,100,1,1)==1,"tick-rounded equality and strict buffer");
}

void RegimeChecks()
{
   PaxContext evidence={};
   evidence.efficiency=0.6;
   evidence.overlap=0.4;
   evidence.mean_range=5;
   evidence.normalized_range=1.7;
   PaxClassifyContext(STRUCT_BULLISH,true,evidence);
   Expect(evidence.regime==REGIME_TREND_UP && evidence.volatility==VOLATILITY_HIGH &&
          evidence.reason=="STRUCTURE_AND_DIRECTIONAL_EFFICIENCY","regime bullish with independent high volatility");
   Expect(evidence.thresholds.trend_min_efficiency==0.35 && evidence.thresholds.range_min_reactions==2 &&
          evidence.version==PAX_RULE_VERSION,"regime returns configured evidence thresholds and rule version");
   PaxClassifyContext(STRUCT_BEARISH,true,evidence);
   Expect(evidence.regime==REGIME_TREND_DOWN,"regime bearish with confirmed directional structure");
   evidence.efficiency=0.2;
   evidence.overlap=0.55;
   evidence.boundary_reactions=2;
   evidence.normalized_range=0.5;
   PaxClassifyContext(STRUCT_RANGING,true,evidence);
   Expect(evidence.regime==REGIME_RANGE && evidence.volatility==VOLATILITY_LOW,"ranging evidence with low volatility");
   PaxClassifyContext(STRUCT_TRANSITION,true,evidence);
   Expect(evidence.regime==REGIME_TRANSITION,"structural transition is independent of directional efficiency");
   PaxClassifyContext(STRUCT_RANGING,false,evidence);
   Expect(evidence.regime==REGIME_UNKNOWN && evidence.volatility==VOLATILITY_UNKNOWN && PaxRatio(0,0)==0,
          "warm-up and zero denominator are explicit");
}

void ChartChecks(const PaxFrameAnalysis &frame,const PaxIntelEvent &marks[])
{
   const long chart=ChartID();
   const string user_name="PAX2.fixture.user."+IntegerToString((long)GetMicrosecondCount());
   const bool created=ObjectCreate(chart,user_name,OBJ_HLINE,0,0,100) && ObjectFind(chart,user_name)>=0;
   Expect(created,"chart fixture creates external user-owned object");
   if(!created) return;
   CPaxIntelligenceRenderer render;
   render.Bind(chart,true,true,true,true);
   string panel[]={"Fixture H1"};
   render.Draw(frame,marks,panel,"Fixture execution disarmed");
   const string owned=render.OwnedName(0);
   Expect(render.Count()>2 && owned!="" && ObjectFind(chart,owned)>=0,"chart renders and verifies owned objects");
   bool kinds=false;
   for(int i=0;i<render.Count();i++)
   {
      const string name=render.OwnedName(i);
      if(ObjectGetInteger(chart,name,OBJPROP_TYPE)==OBJ_TEXT &&
         StringFind(ObjectGetString(chart,name,OBJPROP_TEXT),"[2024.")>=0)
         kinds=true;
   }
   Expect(kinds,"rendered annotation includes actual confirmation time");
   render.Clear();
   Expect(ObjectFind(chart,owned)<0 && ObjectFind(chart,user_name)>=0,"chart cleanup removes only owned objects");
   const bool removed=ObjectDelete(chart,user_name) && ObjectFind(chart,user_name)<0;
   Expect(removed,"fixture removes its own external test object");
}

void BaseChecks(const PaxIntelRules &rules,const PaxCalendarWindow &calendar[])
{
   const int anchors[]={100,125,85,125,85,125};
   PaxObservation bars[];
   Fixture(anchors,6,PERIOD_M15,bars);
   Reprice(bars[24],120,123,119,121);
   Reprice(bars[25],121,123,119,122);
   Reprice(bars[26],121,144,119,141);
   Reprice(bars[27],126,130,120,121);
   Reprice(bars[28],121,130,120,128);
   Reprice(bars[29],125,127,110,113);
   ArrayResize(bars,30);
   Replay("displacement-base lifecycle",bars,calendar,rules);
   CPaxIntelligenceStream base_stream;
   base_stream.Configure("EURUSD",PERIOD_M15,160,1,rules);
   PaxObservation selected[1];
   PaxIntelEvent candidate;
   string id="";
   bool fresh=false,partial=false,tested=false;
   for(int i=0;i<30;i++)
   {
      selected[0]=bars[i];
      base_stream.Apply(selected,calendar);
      if(i<25) continue;
      PaxFrameAnalysis snapshot;
      base_stream.Snapshot(false,snapshot);
      if(i==25)
         Expect(!Find(base_stream,INT_BASE_ZONE,SCALE_INTERNAL,-1,"Z_DEMAND",candidate),
                "demand cannot exist before directional departure");
      if(i==26 && Find(base_stream,INT_BASE_ZONE,SCALE_INTERNAL,-1,"Z_DEMAND",candidate))
         id=candidate.id;
      for(int j=0;j<snapshot.zone_count;j++)
      {
         const PaxZone zone=snapshot.zones[j];
         if(id=="" || zone.id!=id) continue;
         if(i==26) fresh=zone.state==Z_FRESH && zone.lower==119 && zone.upper==123 && zone.age_bars==0;
         if(i==27) partial=zone.state==Z_PARTIALLY_PENETRATED && zone.age_bars==1;
         if(i==28) tested=zone.state==Z_TESTED && zone.reactions==1;
      }
   }
   Expect(fresh && partial && tested &&
          Find(base_stream,INT_ZONE_INVALID,SCALE_INTERNAL,-1,"CLOSED_THROUGH_ZONE",candidate,119),
          "demand zone publishes fresh partial tested and invalid states with age");
   for(int i=0;i<ArraySize(bars);i++)
   {
      const MqlRates original=bars[i].rates;
      Reprice(bars[i],300-original.open,300-original.low,300-original.high,300-original.close);
   }
   Replay("supply mirror",bars,calendar,rules);
   CPaxIntelligenceStream mirror;
   mirror.Configure("EURUSD",PERIOD_M15,160,1,rules);
   mirror.Apply(bars,calendar);
   Expect(Find(mirror,INT_BASE_ZONE,SCALE_INTERNAL,1,"Z_SUPPLY",candidate,177) &&
          candidate.confirmed_at==bars[26].confirmed_at,"supply mirrors base and later displacement");
}

void DailyAndSessionChecks(const PaxIntelRules &rules,const PaxCalendarWindow &calendar[])
{
   const int anchors[]={100,120,90,135,105,150,115,165,125};
   PaxObservation bars[];
   Fixture(anchors,6,PERIOD_H1,bars);
   CPaxIntelligenceStream periods;
   periods.Configure("EURUSD",PERIOD_H1,160,1,rules,0,6*3600);
   periods.Apply(bars,calendar);
   PaxFrameAnalysis snapshot;
   periods.Snapshot(false,snapshot);
   bool daily=false,session=false;
   for(int i=0;i<snapshot.level_count;i++)
   {
      if(snapshot.liquidity[i].origin==LEVEL_DAY) daily=true;
      if(snapshot.liquidity[i].origin==LEVEL_SESSION) session=true;
   }
   Expect(daily && session,"completed day and configured session contribute liquidity levels");

   PaxIntelligenceSnapshot multi={};
   const ENUM_TIMEFRAMES frames[]={PERIOD_D1,PERIOD_H4,PERIOD_H1,PERIOD_M15,PERIOD_M5};
   const int descending[]={200,180,210,165,195,150,185,135,175};
   for(int i=0;i<5;i++)
   {
      if(i==2) Fixture(descending,6,frames[i],bars);
      else Fixture(anchors,6,frames[i],bars);
      CPaxIntelligenceStream stream;
      stream.Configure("EURUSD",frames[i],160,1,rules);
      stream.Apply(bars,calendar);
      stream.Snapshot(false,multi.frames[i]);
   }
   PaxSummarizeDirection(multi,false);
   Expect(multi.conflict && multi.bullish_frames==4 && multi.bearish_frames==1,
          "five independent historical frames report directional conflict");
   PaxSummarizeDirection(multi,true);
   Expect(!multi.conflict && multi.bullish_frames==0 && multi.bearish_frames==0,
          "disconnected analytical frames cannot inflate connected agreement");
}

int OnStart()
{
   result_file=FileOpen("PAX1IntelligenceTest.log",FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
   if(result_file==INVALID_HANDLE) return 1;
   Line("PAX2_NATIVE_STARTED");
   PaxIntelRules rules;
   PaxDefaultIntelRules(rules);
   PaxCalendarWindow empty[];
   CandleChecks();
   RegimeChecks();
   BaseChecks(rules,empty);
   DailyAndSessionChecks(rules,empty);
   const int bullish[]={100,120,90,135,105,150,115,165,125};
   const int bearish[]={200,180,210,165,195,150,185,135,175};
   const int ranging[]={100,125,85,125,85,125,85,125,85};
   PaxObservation bars[];
   Fixture(bullish,6,PERIOD_H1,bars);
   Replay("established bullish",bars,empty,rules);
   CPaxIntelligenceStream initial_legs;
   initial_legs.Configure("EURUSD",PERIOD_H1,160,1,rules);
   PaxObservation first_legs[17];
   for(int i=0;i<17;i++) first_legs[i]=bars[i];
   initial_legs.Apply(first_legs,empty);
   PaxFrameAnalysis first_view;
   initial_legs.Snapshot(false,first_view);
   PaxIntelEvent first_event;
   Expect(first_view.external_state==STRUCT_UNKNOWN &&
          !Find(initial_legs,INT_PROGRESSION,SCALE_EXTERNAL,1,"",first_event) &&
          !Find(initial_legs,INT_PROGRESSION,SCALE_EXTERNAL,-1,"",first_event),
          "first eligible swings establish references without fabricating progressions");
   CPaxIntelligenceStream main;
   main.Configure("EURUSD",PERIOD_H1,160,1,rules);
   Expect(main.Apply(bars,empty)=="","bullish history accepted");
   PaxFrameAnalysis frame;
   main.Snapshot(false,frame);
   Expect(frame.external_state==STRUCT_BULLISH && frame.protected_level.price==113 &&
          frame.history==HISTORICAL_ANALYSIS_READY && frame.connected==CONNECTED_ANALYSIS_UNAVAILABLE,
          "external trend, protected low and independent historical readiness");
   PaxIntelEvent event;
   Expect(Find(main,INT_PROGRESSION,SCALE_EXTERNAL,1,"HH",event,137) &&
          event.source.rates.time==bars[18].rates.time && event.confirmed_at==bars[22].confirmed_at,
          "external HH exact source price and confirmation candle");
   Expect(Find(main,INT_PROGRESSION,SCALE_EXTERNAL,-1,"HL",event,103),"external HL priced at 103");
   Expect(Find(main,INT_BOS,SCALE_EXTERNAL,1,"WEAK_CLOSE",event,122) && event.close_price>123 &&
          event.trigger_open>bars[10].rates.time && Count(main,INT_BOS,SCALE_EXTERNAL,122)==1,
          "one closing bullish BOS against previously confirmed 122");
   Expect(Find(main,INT_ZONE,SCALE_INTERNAL,1,"Z_RESISTANCE",event) && event.measurement>event.level &&
          frame.zone_count>0 && frame.level_count>0,"clustered support resistance and liquidity published");
   Line("PAX2_EXAMPLE,"+frame.explanation+" "+frame.context.reason+
        " protected_low="+DoubleToString(frame.protected_level.price,2));
   PaxIntelEvent marks[];
   const int start=MathMax(0,main.EventsStored()-35);
   ArrayResize(marks,main.EventsStored()-start);
   for(int i=0;i<ArraySize(marks);i++) main.ReadEvent(start+i,marks[i]);
   ChartChecks(frame,marks);

   Fixture(bearish,6,PERIOD_H1,bars);
   Replay("established bearish",bars,empty,rules);
   CPaxIntelligenceStream down;
   down.Configure("EURUSD",PERIOD_H1,160,1,rules);
   down.Apply(bars,empty);
   down.Snapshot(false,frame);
   Expect(frame.external_state==STRUCT_BEARISH && frame.protected_level.price==187,
          "external bearish progression and protected high");
   Line("PAX2_CASE,bearish,"+EnumToString(frame.external_state)+",protected="+DoubleToString(frame.protected_level.price,2));
   TraceStructure(down,"bearish");
   Expect(Find(down,INT_PROGRESSION,SCALE_EXTERNAL,-1,"LL",event,163) &&
          Find(down,INT_PROGRESSION,SCALE_EXTERNAL,1,"LH",event,197) &&
          Find(down,INT_BOS,SCALE_EXTERNAL,-1,"",event,178),"bearish LH LL and closing BOS");

   Fixture(ranging,6,PERIOD_H1,bars);
   Replay("equal highs and lows and range",bars,empty,rules);
   CPaxIntelligenceStream range;
   range.Configure("EURUSD",PERIOD_H1,160,1,rules);
   range.Apply(bars,empty);
   range.Snapshot(false,frame);
   Expect(frame.external_state==STRUCT_RANGING &&
          Find(range,INT_PROGRESSION,SCALE_EXTERNAL,1,"EH",event,127) &&
          Find(range,INT_PROGRESSION,SCALE_EXTERNAL,-1,"EL",event,83),"range with exact equal highs and lows");
   Line("PAX2_CASE,range,"+EnumToString(frame.external_state)+
        ",EH="+IntegerToString((int)Find(range,INT_PROGRESSION,SCALE_EXTERNAL,1,"EH",event,127))+
        ",EL="+IntegerToString((int)Find(range,INT_PROGRESSION,SCALE_EXTERNAL,-1,"EL",event,83)));
   TraceStructure(range,"range");
   Expect(Find(range,INT_ZONE_REACTION,SCALE_INTERNAL,-1,"SEPARATED_REACTION",event),"observable separated support reaction");

   Fixture(ranging,6,PERIOD_H1,bars);
   ArrayResize(bars,33);
   Reprice(bars[26],100,130,96,112);
   Reprice(bars[27],102,114,78,104);
   Reprice(bars[28],104,138,103,136);
   Reprice(bars[29],130,132,109,111);
   Reprice(bars[30],111,137,110,135);
   Reprice(bars[31],134,135,108,110);
   Reprice(bars[32],110,137,109,135);
   Replay("failed breakout, sweeps and later closing breakout",bars,empty,rules);
   CPaxIntelligenceStream sweeps;
   sweeps.Configure("EURUSD",PERIOD_H1,160,1,rules);
   sweeps.Apply(bars,empty);
   Expect(Find(sweeps,INT_WICK,SCALE_EXTERNAL,1,"WICK_ONLY",event,127) &&
          event.trigger_open==bars[26].rates.time,"failed breakout records wick only at first penetration");
   Expect(Find(sweeps,INT_SWEEP,SCALE_EXTERNAL,1,"BEARISH_SWEEP_CANDIDATE",event,127) &&
          event.measurement==3 && event.wick==18 && event.confirmed_at==bars[26].confirmed_at,
          "bearish sweep exact penetration wick and timestamp");
   Expect(Find(sweeps,INT_SWEEP,SCALE_EXTERNAL,-1,"BULLISH_SWEEP_CANDIDATE",event,83) &&
          event.measurement==5 && event.trigger_open==bars[27].rates.time,"bullish sweep exact penetration and trigger");
   Expect(Find(sweeps,INT_BOS,SCALE_EXTERNAL,1,"STRONG_DISPLACEMENT",event,127) &&
          event.trigger_open==bars[28].rates.time && event.close_price==136,
          "closing displacement after wick is a distinct BOS");
   Expect(Count(sweeps,INT_BOS,SCALE_EXTERNAL,127)==1 &&
          Count(sweeps,INT_REPEAT_TEST,SCALE_EXTERNAL,127)==1,
          "two later recrosses retain one BOS and emit one repeat-test record");
   Expect(Find(sweeps,INT_ZONE_FLIP,SCALE_INTERNAL,-1,"Z_SUPPORT",event),"resistance becomes support on closing break");

   Fixture(bullish,6,PERIOD_H1,bars);
   ArrayResize(bars,32);
   Reprice(bars[31],110,112,83,85);
   Replay("CHoCH without reversal",bars,empty,rules);
   CPaxIntelligenceStream change;
   change.Configure("EURUSD",PERIOD_H1,160,1,rules);
   change.Apply(bars,empty);
   change.Snapshot(false,frame);
   Expect(frame.external_state==STRUCT_TRANSITION &&
          Find(change,INT_CHOCH,SCALE_EXTERNAL,-1,"",event,103) && event.trend==STRUCT_BULLISH &&
          event.trigger_open==bars[31].rates.time,"protected low breach records prior trend without declaring reversal");

   Fixture(bullish,6,PERIOD_H1,bars);
   ArrayResize(bars,33);
   Reprice(bars[31],110,112,83,85);
   Reprice(bars[32],87,113,86,110);
   Replay("failed CHoCH",bars,empty,rules);
   CPaxIntelligenceStream failed;
   failed.Configure("EURUSD",PERIOD_H1,160,1,rules);
   failed.Apply(bars,empty);
   failed.Snapshot(false,frame);
   Expect(frame.external_state==STRUCT_BULLISH &&
          Find(failed,INT_TRANSITION_FAILED,SCALE_EXTERNAL,-1,"",event,103),"reclaim fails candidate and restores prior state");

   Fixture(bullish,6,PERIOD_H1,bars);
   Reprice(bars[31],110,112,83,85);
   Reprice(bars[32],79,81,73,75);
   for(int i=33;i<=44;i++)
   {
      const int price=i<=38 ? 75+(i-32)*4 : 99-(i-38)*5;
      Reprice(bars[i],price-1,price+2,price-2,price);
   }
   ArrayResize(bars,44);
   Replay("opposite structure confirmation",bars,empty,rules);
   CPaxIntelligenceStream opposite;
   opposite.Configure("EURUSD",PERIOD_H1,160,1,rules);
   opposite.Apply(bars,empty);
   opposite.Snapshot(false,frame);
   Expect(frame.external_state==STRUCT_BEARISH &&
          Find(opposite,INT_TRANSITION_CONFIRMED,SCALE_EXTERNAL,-1,"TWO_POST_CHOCH_LEGS",event),
          "two post-CHoCH legs confirm opposite structure");

   Fixture(bullish,6,PERIOD_H4,bars);
   bars[10].observed_at+=120;
   bars[10].confirmed_at+=120;
   Replay("higher timeframe delayed confirmation",bars,empty,rules);
   CPaxIntelligenceStream delayed;
   delayed.Configure("EURUSD",PERIOD_H4,160,1,rules);
   PaxObservation prefix[10];
   for(int i=0;i<10;i++) prefix[i]=bars[i];
   delayed.Apply(prefix,empty);
   Expect(!Find(delayed,INT_SWING,SCALE_EXTERNAL,1,"",event,122),"H4 external swing unavailable before right confirmation");
   PaxObservation one[1];
   one[0]=bars[10];
   delayed.Apply(one,empty);
   Expect(Find(delayed,INT_SWING,SCALE_EXTERNAL,1,"",event,122) &&
          event.confirmed_at==bars[10].nominal_close+120,"H4 swing records late actual observation time");

   Fixture(bullish,6,PERIOD_M5,bars);
   const datetime gap_start=bars[15].rates.time;
   for(int i=15;i<ArraySize(bars);i++) Delay(bars[i],600);
   Replay("unexpected missing candles",bars,empty,rules);
   PaxCalendarWindow declared[1];
   declared[0].start_at=gap_start;
   declared[0].end_at=gap_start+600;
   declared[0].expected_open=false;
   Replay("declared session gap",bars,declared,rules);
   CPaxIntelligenceStream calendar_stream;
   calendar_stream.Configure("EURUSD",PERIOD_M5,160,1,rules);
   calendar_stream.Apply(bars,declared);
   Expect(Find(calendar_stream,INT_GAP,SCALE_EXTERNAL,0,"GAP_DECLARED_CLOSURE",event) &&
          PaxClassifyGap(gap_start,gap_start+600,empty)==GAP_UNKNOWN,"declared closure distinct from unknown gap");
   declared[0].expected_open=true;
   Expect(PaxClassifyGap(gap_start,gap_start+600,declared)==GAP_EXPECTED_OPEN,"known expected-open gap classified separately");
   PaxCalendarWindow parsed[];
   Expect(PaxParseCalendar("C|2024.02.02 21:00|2024.02.04 22:00",parsed) && ArraySize(parsed)==1 &&
          !PaxParseCalendar("C|nonsense|2024.02.04 22:00",parsed),"explicit calendar accepts canonical windows and rejects invalid input");

   Fixture(bullish,6,PERIOD_M5,bars);
   Reprice(bars[12],100,101,99,-1);
   Replay("invalid prices",bars,empty,rules,false);
   Fixture(bullish,6,PERIOD_M5,bars);
   bars[12]=bars[11];
   bars[12].rates.close+=1;
   Replay("duplicate timestamp",bars,empty,rules,false,"HISTORY_REVISION");
   Fixture(bullish,6,PERIOD_M5,bars);
   Reprice(bars[8],100,100,100,100);
   Replay("zero-range bar",bars,empty,rules);

   Fixture(bullish,6,PERIOD_M5,bars);
   ArrayResize(bars,4);
   Replay("insufficient warm-up",bars,empty,rules);
   CPaxIntelligenceStream warming;
   warming.Configure("EURUSD",PERIOD_M5,160,1,rules);
   warming.Apply(bars,empty);
   warming.Snapshot(false,frame);
   Expect(frame.history==HISTORY_WARMING && frame.external_state==STRUCT_UNKNOWN,"short history remains warming");
   const int ambiguous[]={100,105,101,103};
   Fixture(ambiguous,6,PERIOD_M5,bars);
   Reprice(bars[9],101,130,70,102);
   Replay("ambiguous outside bar",bars,empty,rules);
   CPaxIntelligenceStream both;
   both.Configure("EURUSD",PERIOD_M5,160,1,rules);
   both.Apply(bars,empty);
   Expect(Find(both,INT_SWING,SCALE_EXTERNAL,1,"AMBIGUOUS_OUTSIDE",event,130) &&
          Find(both,INT_SWING,SCALE_EXTERNAL,-1,"AMBIGUOUS_OUTSIDE",event,70) &&
          !Find(both,INT_PROGRESSION,SCALE_EXTERNAL,1,"",event,130),"dual pivot records observations without promoting legs");

   Fixture(bullish,6,PERIOD_M5,bars);
   CPaxIntelligenceStream retry;
   retry.Configure("EURUSD",PERIOD_M5,160,1,rules);
   PaxObservation pair[2];
   pair[0]=bars[0];
   pair[1]=bars[1];
   pair[1].confirmed_at=pair[1].rates.time;
   Expect(retry.Apply(pair,empty)=="FORMING_OR_INVALID_CLOCK" && retry.BarsProcessed()==0,"failed batch leaves watermark untouched");
   pair[1]=bars[1];
   Expect(retry.Apply(pair,empty)=="" && retry.BarsProcessed()==2 && retry.Apply(pair,empty)=="" &&
          retry.BarsProcessed()==2,"retry commits once and repeated batch is idempotent");
   pair[0].rates.close+=1;
   Expect(retry.Apply(pair,empty)=="HISTORY_REVISION" && retry.Watermark()==bars[1].rates.time,
          "historical OHLC revision is rejected before mutation");
   pair[0]=bars[1]; pair[1]=bars[0];
   Expect(retry.Apply(pair,empty)=="TIMESTAMP_REGRESSION","out-of-order append is rejected");
   one[0]=bars[2];
   one[0].symbol="GBPUSD";
   Expect(retry.Apply(one,empty)=="WRONG_STREAM","symbol isolation rejects other instrument");
   one[0]=bars[2];
   one[0].timeframe=PERIOD_M15;
   Expect(retry.Apply(one,empty)=="WRONG_STREAM","timeframe isolation rejects another stream");
   const int flat[]={100,100};
   // Keep this retention fixture within one day so period-level emission is absent.
   Fixture(flat,1100,PERIOD_M1,bars);
   CPaxIntelligenceStream bounded;
   bounded.Configure("EURUSD",PERIOD_M1,64,1,rules);
   bool accepted=true;
   for(int i=0;i<ArraySize(bars);i++)
   {
      one[0]=bars[i];
      if(bounded.Apply(one,empty)!="") accepted=false;
   }
   Expect(accepted && bounded.BarsProcessed()==1101 && bounded.EventsStored()==PAX_EVENT_CAP &&
          bounded.ReadEvent(0,event) && event.trigger_open==bars[77].rates.time,
          "bounded ring retains newest events in chronological order");
   one[0]=bars[0];
   Expect(bounded.Apply(one,empty)=="OUTSIDE_RETAINED_HISTORY" &&
          bounded.Watermark()==bars[1100].rates.time,"retention boundary does not imply revision coverage");
   Line(StringFormat("PAX2_NATIVE_RESULT,passed=%d,failed=%d",native_pass,native_fail));
   FileClose(result_file);
   return native_fail==0 ? 0 : 1;
}
