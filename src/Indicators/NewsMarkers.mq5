//+------------------------------------------------------------------+
//| NewsMarkers.mq5                                                  |
//| Chart-only economic-calendar news arrows for the chart symbol.   |
//|                                                                  |
//| Split out from SessionMarkers so the Risk Panel's NEWS switch    |
//| can show or hide news independently of the session lines. This   |
//| is a plain indicator with no on-chart panel; configure it in the |
//| MT5 indicator Inputs tab.                                        |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property description "Economic-calendar news arrows for this chart's currencies."
#property indicator_chart_window
#property indicator_plots 0
#property indicator_buffers 0

//--- Importance levels for the news filter (matches MT5 calendar).
enum ENUM_NM_IMPORTANCE
  {
   NM_IMP_LOW=1,      // Low and above
   NM_IMP_MODERATE=2, // Moderate and above
   NM_IMP_HIGH=3      // High only
  };

//============================== News ================================
input string InpNewsHeader="=== News (MT5 Economic Calendar) ==="; // ---
input string InpNewsCurrencies="";        // Currencies, comma list (blank=auto)
input ENUM_NM_IMPORTANCE InpNewsMinImportance=NM_IMP_MODERATE; // Minimum importance
input int    InpNewsDaysBack=14;          // Days of past news to draw
input int    InpNewsDaysAhead=14;         // Days of upcoming news to draw
input bool   InpNewsLabels=true;          // Label news arrows with event name
input int    InpNewsArrowSize=1;          // News arrow size (1-5)
input color  InpNewsHighColor=clrRed;     // High-importance color
input color  InpNewsModerateColor=clrDarkOrange; // Moderate-importance color
input color  InpNewsLowColor=clrSilver;   // Low-importance color

//--- Feature prefix. Cleanup only ever touches objects we own.
const string PREFIX="NM_";

datetime last_closed_bar=0;

//+------------------------------------------------------------------+
//| Draw one news arrow we own. 'up' = draw an up arrow below the bar |
//| (bullish/buy candle); otherwise a down arrow above it.           |
//+------------------------------------------------------------------+
void DrawArrow(const string name,const datetime when,const double price,
               const color clr,const int size,const bool up,const string tooltip)
  {
   if(ObjectFind(0,name)<0)
      if(!ObjectCreate(0,name,OBJ_ARROW,0,when,price)) return;
   // 233 = solid up arrow, 234 = solid down arrow (Wingdings).
   ObjectSetInteger(0,name,OBJPROP_ARROWCODE,up?233:234);
   ObjectSetInteger(0,name,OBJPROP_TIME,0,when);
   ObjectSetDouble(0,name,OBJPROP_PRICE,0,price);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,MathMax(1,size));
   // up arrow hangs below its anchor (at the low); down arrow sits above it.
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,up?ANCHOR_TOP:ANCHOR_BOTTOM);
   ObjectSetInteger(0,name,OBJPROP_BACK,true);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,true); // clickable for details
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,10);
   ObjectSetString(0,name,OBJPROP_TOOLTIP,tooltip=="" ? "\n" : tooltip);
  }

//+------------------------------------------------------------------+
//| Currencies to match: explicit input, else the chart symbol's     |
//| base and quote codes.                                            |
//+------------------------------------------------------------------+
void ResolveCurrencies(string &out[])
  {
   ArrayResize(out,0);
   string src=InpNewsCurrencies;
   if(StringLen(src)==0)
     {
      // Prefer the symbol's own declared currencies when the broker exposes
      // them; fall back to the first and last three letters of the name.
      string base=SymbolInfoString(_Symbol,SYMBOL_CURRENCY_BASE);
      string profit=SymbolInfoString(_Symbol,SYMBOL_CURRENCY_PROFIT);
      if(StringLen(base)==3) { ArrayResize(out,ArraySize(out)+1); out[ArraySize(out)-1]=base; }
      if(StringLen(profit)==3 && profit!=base)
        { ArrayResize(out,ArraySize(out)+1); out[ArraySize(out)-1]=profit; }
      if(ArraySize(out)==0 && StringLen(_Symbol)>=6)
        {
         string a=StringSubstr(_Symbol,0,3);
         string b=StringSubstr(_Symbol,3,3);
         ArrayResize(out,2); out[0]=a; out[1]=b;
        }
      return;
     }
   // Split the comma list the user typed.
   int start=0;
   for(int i=0;i<=StringLen(src);i++)
     {
      if(i==StringLen(src) || StringGetCharacter(src,i)==',')
        {
         string piece=StringSubstr(src,start,i-start);
         StringTrimLeft(piece); StringTrimRight(piece);
         if(StringLen(piece)>0)
           { ArrayResize(out,ArraySize(out)+1); out[ArraySize(out)-1]=piece; }
         start=i+1;
        }
     }
  }

//+------------------------------------------------------------------+
//| "Actual / Forecast / Previous" line for a calendar value, using  |
//| only the figures the event actually carries. Upcoming events     |
//| usually have no actual yet.                                      |
//+------------------------------------------------------------------+
string CalendarFigures(const MqlCalendarValue &v)
  {
   string s="";
   if(v.HasActualValue())   s+="Actual "+DoubleToString(v.GetActualValue(),2)+"  ";
   if(v.HasForecastValue()) s+="Forecast "+DoubleToString(v.GetForecastValue(),2)+"  ";
   if(v.HasPreviousValue()) s+="Previous "+DoubleToString(v.GetPreviousValue(),2);
   StringTrimRight(s);
   return s;
  }

string ImportanceText(const ENUM_CALENDAR_EVENT_IMPORTANCE imp)
  {
   switch(imp)
     {
      case CALENDAR_IMPORTANCE_HIGH:     return "High";
      case CALENDAR_IMPORTANCE_MODERATE: return "Moderate";
      case CALENDAR_IMPORTANCE_LOW:      return "Low";
     }
   return "None";
  }

//+------------------------------------------------------------------+
//| Draw news arrows from the MT5 economic calendar.                 |
//+------------------------------------------------------------------+
void DrawNews()
  {
   if(_Period>=PERIOD_D1) return; // news arrows clutter Daily+; intraday only

   datetime now=TimeTradeServer();
   if(now<=0) now=TimeCurrent();
   datetime from=now-(datetime)(MathMax(0,InpNewsDaysBack)*86400);
   datetime to=now+(datetime)(MathMax(0,InpNewsDaysAhead)*86400);

   string currencies[];
   ResolveCurrencies(currencies);
   if(ArraySize(currencies)==0) return;

   bool any=false;
   for(int c=0;c<ArraySize(currencies);c++)
     {
      MqlCalendarValue values[];
      int n=CalendarValueHistory(values,from,to,NULL,currencies[c]);
      if(n<=0) continue;
      any=true;

      for(int i=0;i<n;i++)
        {
         if(values[i].time<from || values[i].time>to) continue;

         MqlCalendarEvent evt;
         if(!CalendarEventById(values[i].event_id,evt)) continue;
         if((int)evt.importance<(int)InpNewsMinImportance) continue;

         color clr=InpNewsLowColor;
         if(evt.importance==CALENDAR_IMPORTANCE_HIGH)     clr=InpNewsHighColor;
         else if(evt.importance==CALENDAR_IMPORTANCE_MODERATE) clr=InpNewsModerateColor;

         // Orient the arrow to the candle at the event time: a bullish (buy)
         // candle gets an up arrow under its low, a bearish (sell) candle a
         // down arrow over its high. Events past the last bar have no candle
         // yet, so ride the current price with a down arrow.
         datetime et=values[i].time;
         double price;
         bool up;
         if(et>iTime(_Symbol,_Period,0))
           {
            price=SymbolInfoDouble(_Symbol,SYMBOL_BID);
            up=false;
           }
         else
           {
            int shift=iBarShift(_Symbol,_Period,et,false);
            if(shift<0) shift=0;
            double o=iOpen(_Symbol,_Period,shift);
            double cl=iClose(_Symbol,_Period,shift);
            up=(cl>=o); // bullish candle -> arrow points up from below
            price=up ? iLow(_Symbol,_Period,shift) : iHigh(_Symbol,_Period,shift);
           }
         if(price<=0) continue;

         // Tooltip: title, importance, time, then the numbers if present.
         string tip=currencies[c]+" "+evt.name+"\n"+
                    ImportanceText(evt.importance)+" | "+
                    TimeToString(et,TIME_DATE|TIME_MINUTES);
         string figures=CalendarFigures(values[i]);
         if(figures!="") tip=tip+"\n"+figures;

         string name=PREFIX+IntegerToString((long)values[i].event_id)+"_"+
                     IntegerToString((long)et);
         DrawArrow(name,et,price,clr,InpNewsArrowSize,up,tip);
        }
     }

   if(!any)
      Print("NewsMarkers: no calendar data. Enable 'Allow news' in Tools > ",
            "Options > Community/Calendar, and use a MetaQuotes demo/real login.");
  }

//+------------------------------------------------------------------+
//| Rebuild our arrows. Cheap and bounded by the news window.        |
//+------------------------------------------------------------------+
void RefreshAll()
  {
   ObjectsDeleteAll(0,PREFIX);
   DrawNews();
   ChartRedraw();
  }

int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME,"News Markers");
   EventSetTimer(300); // refresh news a few times an hour
   RefreshAll();
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0,PREFIX);
   ChartRedraw();
  }

void OnTimer()
  {
   RefreshAll();
  }

//+------------------------------------------------------------------+
//| Click a news arrow to read its details in an alert.             |
//+------------------------------------------------------------------+
void OnChartEvent(const int id,const long &lparam,const double &dparam,
                  const string &sparam)
  {
   if(id==CHARTEVENT_OBJECT_CLICK && StringFind(sparam,PREFIX)==0)
     {
      string tip=ObjectGetString(0,sparam,OBJPROP_TOOLTIP);
      if(StringLen(tip)>0) Alert(tip);
      ObjectSetInteger(0,sparam,OBJPROP_SELECTED,false);
      ChartRedraw();
     }
  }

int OnCalculate(const int rates_total,const int prev_calculated,
                const datetime &time[],const double &open[],const double &high[],
                const double &low[],const double &close[],const long &tick_volume[],
                const long &volume[],const int &spread[])
  {
   // Only rebuild when a new candle closes, not on every tick.
   datetime latest=(datetime)iTime(_Symbol,_Period,1);
   if(latest>0 && latest!=last_closed_bar)
     {
      last_closed_bar=latest;
      RefreshAll();
     }
   return rates_total;
  }
//+------------------------------------------------------------------+
