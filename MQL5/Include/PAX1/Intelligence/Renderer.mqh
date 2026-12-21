#ifndef PAX2_RENDERER
#define PAX2_RENDERER
#include "Types.mqh"

#define PAX_RENDER_CAP 120
#define PAX_RENDER_MARKS 45

class CPaxIntelligenceRenderer
{
private:
   long m_chart;
   string m_owner;
   string m_names[PAX_RENDER_CAP];
   int m_count;
   bool m_structure_visible;
   bool m_zones_visible;
   bool m_liquidity_visible;
   bool m_status_visible;
   ulong m_last_render;
   string m_signature;

   string Make(const string role,const int slot,const ENUM_OBJECT type,const datetime start,
               const double low,const datetime end,const double high)
   {
      if(m_count>=PAX_RENDER_CAP) return "";
      const string name=m_owner+"."+role+"."+IntegerToString(slot);
      if(ObjectFind(m_chart,name)>=0) return "";
      if(!ObjectCreate(m_chart,name,type,0,start,low,end,high) || ObjectFind(m_chart,name)<0) return "";
      if(!ObjectSetString(m_chart,name,OBJPROP_TOOLTIP,m_owner)) return "";
      m_names[m_count++]=name;
      ObjectSetInteger(m_chart,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(m_chart,name,OBJPROP_HIDDEN,true);
      return name;
   }

   void Mark(const PaxIntelEvent &event,const int slot)
   {
      const bool liquidity=event.kind==INT_SWEEP;
      if(liquidity ? !m_liquidity_visible : !m_structure_visible) return;
      if(event.kind==INT_SWING || event.kind==INT_PROGRESSION || event.kind==INT_BOS ||
         event.kind==INT_CHOCH || event.kind==INT_SWEEP)
      {
         const datetime anchor=event.kind==INT_BOS || event.kind==INT_CHOCH || liquidity ?
                               event.trigger_open : event.source.rates.time;
         const string name=Make("event",slot,OBJ_TEXT,anchor,event.level,0,0);
         if(name=="") return;
         const string label=event.kind==INT_BOS ? "BOS" : (event.kind==INT_CHOCH ? "CHoCH" : event.classification);
         string text=label+" ["+TimeToString(event.confirmed_at,TIME_DATE|TIME_MINUTES)+"]";
         if(event.source.rates.time!=anchor)
            text+=" from "+TimeToString(event.source.rates.time,TIME_DATE|TIME_MINUTES);
         ObjectSetString(m_chart,name,OBJPROP_TEXT,text);
         ObjectSetInteger(m_chart,name,OBJPROP_COLOR,liquidity ? clrDarkOrange : (event.side==1 ? clrTomato : clrDeepSkyBlue));
         ObjectSetInteger(m_chart,name,OBJPROP_FONTSIZE,8);
         ObjectSetInteger(m_chart,name,OBJPROP_ANCHOR,event.side==1 ? ANCHOR_LOWER : ANCHOR_UPPER);
      }
   }

public:
   CPaxIntelligenceRenderer() { m_count=0; m_chart=0; m_last_render=0; }

   void Bind(const long chart,const bool structure_visible,const bool zones_visible,
             const bool liquidity_visible,const bool status_visible)
   {
      Clear();
      m_chart=chart;
      m_owner=StringFormat("PAX2.%I64d.%I64u",chart,GetMicrosecondCount());
      m_structure_visible=structure_visible;
      m_zones_visible=zones_visible;
      m_liquidity_visible=liquidity_visible;
      m_status_visible=status_visible;
      m_last_render=0;
      m_signature="";
   }

   void Clear()
   {
      for(int i=0;i<m_count;i++)
         if(ObjectFind(m_chart,m_names[i])>=0 && ObjectGetString(m_chart,m_names[i],OBJPROP_TOOLTIP)==m_owner)
            ObjectDelete(m_chart,m_names[i]);
      m_count=0;
      m_signature="";
   }

   int Count() const { return m_count; }
   string OwnedName(const int index) const { return index>=0 && index<m_count ? m_names[index] : ""; }

   void Draw(const PaxFrameAnalysis &frame,const PaxIntelEvent &events[],
             const string &labels[],const string summary)
   {
      const ulong now=GetTickCount64();
      const string latest=ArraySize(events)>0 ? events[ArraySize(events)-1].id : "";
      string signature=IntegerToString((long)frame.processed_open)+"|"+latest+"|"+summary;
      for(int i=0;i<ArraySize(labels);i++) signature+="|"+labels[i];
      if(m_owner=="" || signature==m_signature || (m_last_render>0 && now-m_last_render<1000)) return;
      Clear();
      m_signature=signature;
      m_last_render=now;
      const int start=MathMax(0,ArraySize(events)-PAX_RENDER_MARKS);
      for(int i=start;i<ArraySize(events);i++)
         Mark(events[i],i-start);
      const datetime right=frame.processed_open+PeriodSeconds(frame.timeframe);
      if(m_zones_visible)
      {
         for(int i=0;i<frame.zone_count && i<PAX_ZONE_CAP;i++)
         {
            const PaxZone zone=frame.zones[i];
            const string name=Make("zone",i,OBJ_RECTANGLE,zone.source.rates.time,zone.lower,right,zone.upper);
            if(name=="") continue;
            ObjectSetInteger(m_chart,name,OBJPROP_BACK,true);
            ObjectSetInteger(m_chart,name,OBJPROP_STYLE,STYLE_DOT);
            ObjectSetInteger(m_chart,name,OBJPROP_COLOR,zone.kind==Z_SUPPORT || zone.kind==Z_DEMAND ? clrSteelBlue : clrIndianRed);
         }
      }
      if(m_liquidity_visible)
      {
         for(int i=0;i<frame.level_count && i<PAX_LEVEL_CAP;i++)
         {
            const string name=Make("liquidity",i,OBJ_HLINE,0,frame.liquidity[i].price,0,0);
            if(name=="") continue;
            ObjectSetInteger(m_chart,name,OBJPROP_COLOR,clrDarkOrange);
            ObjectSetInteger(m_chart,name,OBJPROP_STYLE,STYLE_DOT);
         }
      }
      if(m_status_visible)
      {
         for(int i=0;i<=ArraySize(labels);i++)
         {
            const string name=Make("status",i,OBJ_LABEL,0,0,0,0);
            if(name=="") continue;
            ObjectSetInteger(m_chart,name,OBJPROP_CORNER,CORNER_LEFT_LOWER);
            ObjectSetInteger(m_chart,name,OBJPROP_ANCHOR,ANCHOR_LEFT_LOWER);
            ObjectSetInteger(m_chart,name,OBJPROP_XDISTANCE,10);
            ObjectSetInteger(m_chart,name,OBJPROP_YDISTANCE,10+(ArraySize(labels)-i)*16);
            ObjectSetInteger(m_chart,name,OBJPROP_COLOR,clrSilver);
            ObjectSetInteger(m_chart,name,OBJPROP_FONTSIZE,9);
            ObjectSetString(m_chart,name,OBJPROP_TEXT,i<ArraySize(labels) ? labels[i] : summary);
         }
      }
      ChartRedraw(m_chart);
   }
};
#endif
