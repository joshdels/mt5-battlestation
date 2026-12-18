//+------------------------------------------------------------------+
//| SessionMarkers.mq5                                               |
//| Chart-only vertical lines for trading sessions, day/week splits, |
//| and economic-calendar news aligned to the chart symbol.          |
//|                                                                  |
//| This is a plain indicator. All configuration lives in the MT5    |
//| indicator inputs dialog; there is no on-chart panel.             |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property description "Vertical session, day/week, and news lines for this chart."
#property indicator_chart_window
#property indicator_plots 0
#property indicator_buffers 0

//--- Importance levels for the news filter (matches MT5 calendar).
enum ENUM_SM_IMPORTANCE
  {
   SM_IMP_LOW=1,      // Low and above
   SM_IMP_MODERATE=2, // Moderate and above
   SM_IMP_HIGH=3      // High only
  };

//============================ Sessions ==============================
input string InpSessHeader="=== Sessions (hours are GMT) ===";   // ---
input int    InpServerGmtOffset=0;        // Broker server GMT offset (hours)
input bool   InpShowAsian=true;           // Show Asian (Tokyo) session
input color  InpAsianColor=clrMediumVioletRed; // Asian line color
input bool   InpShowLondon=true;          // Show London session
input color  InpLondonColor=clrDodgerBlue;// London line color
input bool   InpShowNewYork=true;         // Show New York session
input color  InpNewYorkColor=clrOrangeRed;// New York line color
input int    InpAsianOpenHour=0;          // Asian open hour (GMT)
input int    InpAsianCloseHour=9;         // Asian close hour (GMT)
input int    InpLondonOpenHour=8;         // London open hour (GMT)
input int    InpLondonCloseHour=17;       // London close hour (GMT)
input int    InpNewYorkOpenHour=13;       // New York open hour (GMT)
input int    InpNewYorkCloseHour=22;      // New York close hour (GMT)
input bool   InpShowSessionClose=false;   // Also draw session close lines
input bool   InpShowSessionLabels=true;   // Label each session line
input bool   InpLabelsVertical=true;      // Labels run vertically along lines
input int    InpSessionWidth=1;           // Session line thickness
input ENUM_LINE_STYLE InpSessionStyle=STYLE_SOLID; // Session line style
input int    InpSessionDaysBack=14;       // Days of sessions to draw

//==================== Day / Week / Month splits =====================
// These auto-adjust to the chart timeframe so they never get clunky:
//   - Below Daily (incl. H4): day + week lines (no month).
//   - Daily and higher:       week + month lines (no day).
input string InpSplitHeader="=== Day / Week / Month ===";         // ---
input bool   InpShowDaySplit=true;        // Show day separators (intraday only)
input bool   InpSkipWeekendDays=true;     // Skip Saturday/Sunday day lines
input bool   InpShowDayNames=true;        // Label day lines (Mon, Tue, ...)
input color  InpDayColor=clrSlateGray;    // Day line color
input int    InpDayWidth=1;               // Day line thickness
input ENUM_LINE_STYLE InpDayStyle=STYLE_SOLID; // Day line style
input int    InpSplitDaysBack=16;         // How many days of day lines
input bool   InpShowWeekSplit=true;       // Show week separators (Monday)
input color  InpWeekColor=clrGray;        // Week line color
input int    InpWeekWidth=2;              // Week line thickness
input ENUM_LINE_STYLE InpWeekStyle=STYLE_SOLID; // Week line style
input int    InpWeeksBack=16;             // How many weeks of week lines
input bool   InpShowMonthSplit=true;      // Show month separators (Daily+ only)
input bool   InpShowMonthNames=true;      // Label month lines (Jan, Feb, ...)
input color  InpMonthColor=clrNavy;       // Month line color
input int    InpMonthWidth=2;             // Month line thickness
input ENUM_LINE_STYLE InpMonthStyle=STYLE_SOLID; // Month line style
input int    InpMonthsBack=12;            // How many months of month lines

//============================== News ================================
input string InpNewsHeader="=== News (MT5 Economic Calendar) ==="; // ---
input bool   InpShowNews=true;            // Show news lines
input string InpNewsCurrencies="";        // Currencies, comma list (blank=auto)
input ENUM_SM_IMPORTANCE InpNewsMinImportance=SM_IMP_MODERATE; // Minimum importance
input int    InpNewsDaysBack=14;          // Days of past news to draw
input int    InpNewsDaysAhead=14;         // Days of upcoming news to draw
input bool   InpNewsLabels=true;          // Label news arrows with event name
input int    InpNewsArrowSize=1;          // News arrow size (1-5)
input color  InpNewsHighColor=clrRed;     // High-importance color
input color  InpNewsModerateColor=clrDarkOrange; // Moderate-importance color
input color  InpNewsLowColor=clrSilver;   // Low-importance color

//--- Feature prefixes. Cleanup only ever touches objects we own.
const string PREFIX="SM_";
const string PFX_SESS="SM_SESS_";
const string PFX_SPLIT="SM_SPLIT_";
const string PFX_NEWS="SM_NEWS_";

datetime last_closed_bar=0;

//+------------------------------------------------------------------+
//| Draw one vertical line we own.                                   |
//+------------------------------------------------------------------+
void DrawVLine(const string name,const datetime when,const color clr,
               const int width,const ENUM_LINE_STYLE style,
               const string label,const string tooltip)
  {
   if(ObjectFind(0,name)<0)
      if(!ObjectCreate(0,name,OBJ_VLINE,0,when,0)) return;
   ObjectSetInteger(0,name,OBJPROP_TIME,0,when);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,MathMax(1,width));
   ObjectSetInteger(0,name,OBJPROP_STYLE,style);
   ObjectSetInteger(0,name,OBJPROP_BACK,true);     // behind price, above grid
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);   // keep out of object list
   ObjectSetInteger(0,name,OBJPROP_ZORDER,0);
   // A news line is selectable so the user can click it; others are not,
   // so they never interfere with price drawings.
   bool clickable=(StringFind(name,PFX_NEWS)==0);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,clickable);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetString(0,name,OBJPROP_TEXT,label);
   if(tooltip=="")
      ObjectSetString(0,name,OBJPROP_TOOLTIP,"\n"); // "\n" suppresses auto tip
   else
      ObjectSetString(0,name,OBJPROP_TOOLTIP,tooltip);
  }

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
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,true); // clickable for details
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,10);
   ObjectSetString(0,name,OBJPROP_TOOLTIP,tooltip=="" ? "\n" : tooltip);
  }

//+------------------------------------------------------------------+
//| Draw a short text label at the top of the chart, aligned to the  |
//| vertical line at 'when'. Rotated to run along the line.          |
//+------------------------------------------------------------------+
void DrawTopText(const string name,const datetime when,const string text,
                 const color clr,const bool vertical,const double top_frac)
  {
   double pmax=ChartGetDouble(0,CHART_PRICE_MAX,0);
   double pmin=ChartGetDouble(0,CHART_PRICE_MIN,0);
   if(pmax<=0 || pmax<=pmin) return;
   double price=pmax-(pmax-pmin)*top_frac; // distance down from the top edge
   if(ObjectFind(0,name)<0)
      if(!ObjectCreate(0,name,OBJ_TEXT,0,when,price)) return;
   ObjectSetInteger(0,name,OBJPROP_TIME,0,when);
   ObjectSetDouble(0,name,OBJPROP_PRICE,0,price);
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetString(0,name,OBJPROP_FONT,"Tahoma");
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,8);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetDouble(0,name,OBJPROP_ANGLE,vertical?90.0:0.0);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,vertical?ANCHOR_RIGHT_UPPER:ANCHOR_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
  }

//+------------------------------------------------------------------+
//| Short weekday name for a day_of_week value (0=Sun..6=Sat).       |
//+------------------------------------------------------------------+
string WeekdayShort(const int dow)
  {
   static string names[]={"Sun","Mon","Tue","Wed","Thu","Fri","Sat"};
   if(dow>=0 && dow<=6) return names[dow];
   return "";
  }

//+------------------------------------------------------------------+
//| Short month name for a month number (1=Jan..12=Dec).            |
//+------------------------------------------------------------------+
string MonthShort(const int mon)
  {
   static string names[]={"","Jan","Feb","Mar","Apr","May","Jun",
                          "Jul","Aug","Sep","Oct","Nov","Dec"};
   if(mon>=1 && mon<=12) return names[mon];
   return "";
  }

//+------------------------------------------------------------------+
//| Server-time datetime for a GMT wall-clock hour on a GMT day.     |
//| gmt_midnight is 00:00 GMT of the target day.                     |
//+------------------------------------------------------------------+
datetime ServerTimeForGmtHour(const datetime gmt_midnight,const int gmt_hour)
  {
   return gmt_midnight+(datetime)((InpServerGmtOffset+gmt_hour)*3600);
  }

//+------------------------------------------------------------------+
//| Draw session open/close lines over the configured day range.     |
//+------------------------------------------------------------------+
void DrawSessions()
  {
   if(_Period>=PERIOD_H4) return; // sessions clutter H4+; show on H1 and below
   datetime gmt_now=TimeGMT();
   datetime gmt_midnight=gmt_now-(gmt_now%86400); // today 00:00 GMT
   int days=MathMax(1,InpSessionDaysBack);

   for(int d=0; d<=days; d++)
     {
      datetime day0=gmt_midnight-(datetime)(d*86400);
      string key=IntegerToString((long)day0);

      if(InpShowAsian)
        {
         datetime t=ServerTimeForGmtHour(day0,InpAsianOpenHour);
         DrawVLine(PFX_SESS+"ASIA_O_"+key,t,InpAsianColor,InpSessionWidth,InpSessionStyle,"","");
         if(InpShowSessionLabels)
            DrawTopText(PFX_SESS+"ASIA_T_"+key,t,"Asia",InpAsianColor,InpLabelsVertical,0.08);
         if(InpShowSessionClose)
            DrawVLine(PFX_SESS+"ASIA_C_"+key,ServerTimeForGmtHour(day0,InpAsianCloseHour),
                      InpAsianColor,InpSessionWidth,InpSessionStyle,"","");
        }
      if(InpShowLondon)
        {
         datetime t=ServerTimeForGmtHour(day0,InpLondonOpenHour);
         DrawVLine(PFX_SESS+"LON_O_"+key,t,InpLondonColor,InpSessionWidth,InpSessionStyle,"","");
         if(InpShowSessionLabels)
            DrawTopText(PFX_SESS+"LON_T_"+key,t,"London",InpLondonColor,InpLabelsVertical,0.08);
         if(InpShowSessionClose)
            DrawVLine(PFX_SESS+"LON_C_"+key,ServerTimeForGmtHour(day0,InpLondonCloseHour),
                      InpLondonColor,InpSessionWidth,InpSessionStyle,"","");
        }
      if(InpShowNewYork)
        {
         datetime t=ServerTimeForGmtHour(day0,InpNewYorkOpenHour);
         DrawVLine(PFX_SESS+"NY_O_"+key,t,InpNewYorkColor,InpSessionWidth,InpSessionStyle,"","");
         if(InpShowSessionLabels)
            DrawTopText(PFX_SESS+"NY_T_"+key,t,"US",InpNewYorkColor,InpLabelsVertical,0.08);
         if(InpShowSessionClose)
            DrawVLine(PFX_SESS+"NY_C_"+key,ServerTimeForGmtHour(day0,InpNewYorkCloseHour),
                      InpNewYorkColor,InpSessionWidth,InpSessionStyle,"","");
        }
     }
  }

//+------------------------------------------------------------------+
//| Draw day, week, and month separators in server time. Each level  |
//| is gated by the chart timeframe so the chart never gets clunky:  |
//|   day   -> only below Daily (M1..H4)                             |
//|   week  -> all timeframes                                        |
//|   month -> only Daily and higher                                 |
//+------------------------------------------------------------------+
void DrawSplits()
  {
   datetime srv_now=TimeTradeServer();
   if(srv_now<=0) srv_now=TimeCurrent();
   datetime srv_midnight=srv_now-(srv_now%86400);

   bool intraday=(_Period<PERIOD_D1);
   bool daily_up=(_Period>=PERIOD_D1);

   //--- Day lines (intraday only).
   if(InpShowDaySplit && intraday)
     {
      int days=MathMax(1,InpSplitDaysBack);
      for(int d=0; d<=days; d++)
        {
         datetime day0=srv_midnight-(datetime)(d*86400);
         MqlDateTime mdt; TimeToStruct(day0,mdt);
         // Weekends crowd the week boundary (e.g. gold's Sunday open sits next
         // to Monday), so skip Saturday/Sunday day lines when asked.
         if(InpSkipWeekendDays && (mdt.day_of_week==0 || mdt.day_of_week==6))
            continue;
         string key=IntegerToString((long)day0);
         DrawVLine(PFX_SPLIT+"DAY_"+key,day0,InpDayColor,InpDayWidth,InpDayStyle,"","");
         if(InpShowDayNames)
            DrawTopText(PFX_SPLIT+"DAYT_"+key,day0,WeekdayShort(mdt.day_of_week),
                        InpDayColor,InpLabelsVertical,0.01);
        }
     }

   //--- Week lines (every timeframe), anchored on each Monday.
   if(InpShowWeekSplit)
     {
      MqlDateTime wm; TimeToStruct(srv_midnight,wm);
      int back_to_mon=(wm.day_of_week==0)?6:(wm.day_of_week-1);
      datetime monday0=srv_midnight-(datetime)(back_to_mon*86400);
      int weeks=MathMax(1,InpWeeksBack);
      for(int w=0; w<=weeks; w++)
        {
         datetime wk=monday0-(datetime)(w*7*86400);
         DrawVLine(PFX_SPLIT+"WEEK_"+IntegerToString((long)wk),wk,
                   InpWeekColor,InpWeekWidth,InpWeekStyle,"","");
        }
     }

   //--- Month lines (Daily and higher only), anchored on the 1st.
   if(InpShowMonthSplit && daily_up)
     {
      MqlDateTime mm; TimeToStruct(srv_midnight,mm);
      mm.day=1; mm.hour=0; mm.min=0; mm.sec=0;
      int months=MathMax(1,InpMonthsBack);
      for(int k=0; k<=months; k++)
        {
         datetime m0=StructToTime(mm);
         DrawVLine(PFX_SPLIT+"MON_"+IntegerToString((long)m0),m0,
                   InpMonthColor,InpMonthWidth,InpMonthStyle,"","");
         if(InpShowMonthNames)
            DrawTopText(PFX_SPLIT+"MONT_"+IntegerToString((long)m0),m0,
                        MonthShort(mm.mon),InpMonthColor,InpLabelsVertical,0.01);
         // Step back one calendar month.
         mm.mon--;
         if(mm.mon<1) { mm.mon=12; mm.year--; }
        }
     }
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
//| Draw news lines from the MT5 economic calendar.                  |
//+------------------------------------------------------------------+
void DrawNews()
  {
   if(!InpShowNews) return;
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

         string name=PFX_NEWS+IntegerToString((long)values[i].event_id)+"_"+
                     IntegerToString((long)et);
         DrawArrow(name,et,price,clr,InpNewsArrowSize,up,tip);
        }
     }

   if(!any)
      Print("SessionMarkers: no calendar data. Enable 'Allow news' in Tools > ",
            "Options > Community/Calendar, and use a MetaQuotes demo/real login.");
  }

//+------------------------------------------------------------------+
//| Rebuild everything. Cheap: only vertical lines by prefix.        |
//+------------------------------------------------------------------+
void RefreshAll()
  {
   ObjectsDeleteAll(0,PREFIX);
   DrawSplits();   // behind
   DrawSessions();
   DrawNews();     // selectable, drawn last
   ChartRedraw();
  }

int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME,"Session Markers");
   EventSetTimer(300); // refresh sessions/news a few times an hour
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
//| Click a news line to read its details in an alert.               |
//+------------------------------------------------------------------+
void OnChartEvent(const int id,const long &lparam,const double &dparam,
                  const string &sparam)
  {
   if(id==CHARTEVENT_OBJECT_CLICK && StringFind(sparam,PFX_NEWS)==0)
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
