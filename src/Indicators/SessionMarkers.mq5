//+------------------------------------------------------------------+
//| SessionMarkers.mq5                                               |
//| Chart-only vertical lines for trading sessions and day/week/     |
//| month splits aligned to the chart symbol.                        |
//|                                                                  |
//| This is a plain indicator. All configuration lives in the MT5    |
//| indicator inputs dialog; there is no on-chart panel. Economic-   |
//| calendar news arrows live in the separate NewsMarkers indicator  |
//| so they can be toggled independently of these lines.             |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property description "Vertical session and day/week/month lines for this chart."
#property indicator_chart_window
#property indicator_plots 0
#property indicator_buffers 0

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

//--- Feature prefixes. Cleanup only ever touches objects we own.
const string PREFIX="SM_";
const string PFX_SESS="SM_SESS_";
const string PFX_SPLIT="SM_SPLIT_";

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
   // Session and split lines are never selectable, so they never interfere
   // with the user's own price drawings.
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetString(0,name,OBJPROP_TEXT,label);
   if(tooltip=="")
      ObjectSetString(0,name,OBJPROP_TOOLTIP,"\n"); // "\n" suppresses auto tip
   else
      ObjectSetString(0,name,OBJPROP_TOOLTIP,tooltip);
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
   ObjectSetInteger(0,name,OBJPROP_BACK,true);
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
//| Rebuild everything. Cheap: only vertical lines by prefix.        |
//+------------------------------------------------------------------+
void RefreshAll()
  {
   ObjectsDeleteAll(0,PREFIX);
   DrawSplits();   // behind
   DrawSessions();
   ChartRedraw();
  }

int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME,"Session Markers");
   EventSetTimer(300); // refresh sessions a few times an hour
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
