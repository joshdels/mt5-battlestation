//+------------------------------------------------------------------+
//| CandleMarkers.mq5                                                |
//| Chart-only closed-candle pin and doji markers.                   |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property description "Draws pin-bar and doji markers on this chart only."
#property indicator_chart_window
#property indicator_plots 0
#property indicator_buffers 0

#include <Battlestation/Agents/CandleScanner/CandlePatternDetector.mqh>

input double InpMinWickToBody=2.0;
input double InpMinWickOfRange=0.60;
input double InpMaxOppositeWick=0.20;
input double InpMaxDojiBodyOfRange=0.10;
input int    InpPinRangeLookback=5;
input double InpMinWickVsRange=0.65;
input int    InpHighlightBars=750;   // How many closed candles to mark
input int    InpHighlightDays=0;     // >0 overrides bars: trading days to mark

const string PREFIX="CM_";
datetime last_closed_bar=0;

// How many closed candles to review for markers. When InpHighlightDays is set,
// convert that span of days into bars for the current timeframe so the reach is
// expressed in days instead of a per-timeframe bar count; otherwise use the bar
// count directly. Always keep a sane floor.
int HighlightBars()
  {
   if(InpHighlightDays>0)
     {
      int seconds=PeriodSeconds(_Period);
      if(seconds>0)
         return MathMax(20,(int)((long)InpHighlightDays*86400/seconds));
     }
   return MathMax(20,InpHighlightBars);
  }

void DrawMarker(const MqlRates &bar,const string tag,const color marker_color,
                const int width,const long z_order)
  {
   string name=PREFIX+tag+"_"+IntegerToString((long)bar.time);
   if(!ObjectCreate(0,name,OBJ_TREND,0,bar.time,bar.low,bar.time,bar.high)) return;
   ObjectSetInteger(0,name,OBJPROP_COLOR,marker_color);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,width);
   ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_SOLID);
   ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,z_order);
  }

void RefreshMarkers()
  {
   datetime latest=(datetime)iTime(_Symbol,_Period,1);
   if(latest<=0 || latest==last_closed_bar) return;

   ObjectsDeleteAll(0,PREFIX);
   MqlRates rates[];
   ArraySetAsSeries(rates,true);
   int bars=HighlightBars();
   int copied=CopyRates(_Symbol,_Period,1,bars,rates);
   int lookback=MathMax(2,InpPinRangeLookback);
   double min_body=MathMax(1.0,InpMinWickToBody);
   double min_range=MathMin(0.95,MathMax(0.40,InpMinWickOfRange));
   double max_opposite=MathMin(0.40,MathMax(0.0,InpMaxOppositeWick));
   double max_doji=MathMin(0.25,MathMax(0.01,InpMaxDojiBodyOfRange));
   double min_factor=MathMax(0.1,InpMinWickVsRange);

   for(int i=0;i<copied;i++)
     {
      int side=CandlePatternDetector::PinWickSide(rates[i],min_body,min_range,
                                                  max_opposite);
      if(side!=0 && CandlePatternDetector::PinIsSignificant(rates,i,copied,
                       lookback,min_factor,min_body,min_range,max_opposite))
        {
         DrawMarker(rates[i],"PIN",side>0 ? clrDeepSkyBlue : clrYellow,2,80);
         continue;
        }
      if(CandlePatternDetector::IsDoji(rates[i],max_doji))
         DrawMarker(rates[i],"DOJI",clrOrange,1,79);
     }
   last_closed_bar=latest;
   ChartRedraw();
  }

int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME,"Candle Markers");
   RefreshMarkers();
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   ObjectsDeleteAll(0,PREFIX);
   ChartRedraw();
  }

int OnCalculate(const int rates_total,const int prev_calculated,
                const datetime &time[],const double &open[],const double &high[],
                const double &low[],const double &close[],const long &tick_volume[],
                const long &volume[],const int &spread[])
  {
   RefreshMarkers();
   return rates_total;
  }
