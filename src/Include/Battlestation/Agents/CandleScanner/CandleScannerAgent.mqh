//+------------------------------------------------------------------+
//| CandleScannerAgent.mqh                                           |
//| Scans the exact symbol/timeframe combinations open as MT5 tabs.  |
//+------------------------------------------------------------------+
#ifndef BS_CANDLESCANNERAGENT_MQH
#define BS_CANDLESCANNERAGENT_MQH

#include "../../Core/IAgent.mqh"

//--- Native MT5 visual language, shared with SimpleRiskPanel: light raised
//--- controls on a soft grey face, system text, a restrained dark-grey active
//--- state. Keep these in step with the risk panel so the battlestation reads
//--- as one toolkit.
#define CS_UI_PANEL   C'232,232,232'
#define CS_UI_FACE    C'240,240,240'
#define CS_UI_BORDER  C'128,128,128'
#define CS_UI_TEXT    C'32,32,32'
#define CS_UI_MUTED   C'96,96,96'
#define CS_UI_ACTIVE  C'70,70,70'
#define CS_UI_DIVIDER C'180,180,180'

class CandleScannerAgent : public IAgent
  {
private:
   string            m_prefix;
   string            m_ui_prefix;
   string            m_symbols[];
   ENUM_TIMEFRAMES   m_periods[];
   bool              m_enabled[];
   datetime          m_last_bar[];
   string            m_last_result[];
   int               m_count;
   int               m_alert_count;
   int               m_page_size;
   int               m_page;
   bool              m_collapsed;
   int               m_max_open_charts;
   string            m_watch_fingerprint;
   string            m_status;
   bool              m_popup;
   bool              m_sound;
   bool              m_push;
   double            m_min_wick_body;
   double            m_min_wick_range;
   double            m_max_opposite_range;
   double            m_max_doji_body_range;
   int               m_pin_range_lookback;
   double            m_min_wick_factor;
   int               m_highlight_bars;
   datetime          m_highlight_last_bar;
   string            m_highlight_symbol;
   ENUM_TIMEFRAMES   m_highlight_period;

   string PeriodName(const ENUM_TIMEFRAMES period) const
     {
      string name=EnumToString(period);
      if(StringFind(name,"PERIOD_")==0) return StringSubstr(name,7);
      return name;
     }

   string CellName(const int index) const
     {
      return m_ui_prefix+"Cell_"+IntegerToString(index);
     }

   string SafeSymbol(string symbol) const
     {
      StringReplace(symbol,".","_");
      StringReplace(symbol,"#","_");
      return symbol;
     }

   string StateKey(const int index,const string field) const
     {
      return "BS_CANDLE."+SafeSymbol(m_symbols[index])+"."+
             PeriodName(m_periods[index])+"."+field;
     }

   void MakeLabel(const string id,const string text,const int x,const int y,
                  const color text_color=CS_UI_TEXT,const int size=9)
     {
      string name=m_ui_prefix+id;
      ObjectCreate(0,name,OBJ_LABEL,0,0,0);
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_LEFT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
      ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
      ObjectSetInteger(0,name,OBJPROP_COLOR,text_color);
      ObjectSetInteger(0,name,OBJPROP_FONTSIZE,size);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
      ObjectSetInteger(0,name,OBJPROP_ZORDER,301);
      ObjectSetString(0,name,OBJPROP_FONT,"Tahoma");
      ObjectSetString(0,name,OBJPROP_TEXT,text);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
     }

   void MakeButton(const string name,const string text,const int x,const int y,
                   const int width,const int height)
     {
      ObjectCreate(0,name,OBJ_BUTTON,0,0,0);
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
      ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
      ObjectSetInteger(0,name,OBJPROP_XSIZE,width);
      ObjectSetInteger(0,name,OBJPROP_YSIZE,height);
      ObjectSetInteger(0,name,OBJPROP_BGCOLOR,CS_UI_FACE);
      ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,CS_UI_BORDER);
      ObjectSetInteger(0,name,OBJPROP_COLOR,CS_UI_TEXT);
      ObjectSetInteger(0,name,OBJPROP_FONTSIZE,9);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
      ObjectSetInteger(0,name,OBJPROP_ZORDER,302);
      ObjectSetString(0,name,OBJPROP_FONT,"Tahoma");
      ObjectSetString(0,name,OBJPROP_TEXT,text);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
     }

   // A thin native separator, matching the risk panel's section dividers.
   void MakeDivider(const string id,const int x,const int y,const int width)
     {
      string name=m_ui_prefix+id;
      ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
      ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
      ObjectSetInteger(0,name,OBJPROP_XSIZE,width);
      ObjectSetInteger(0,name,OBJPROP_YSIZE,1);
      ObjectSetInteger(0,name,OBJPROP_BGCOLOR,CS_UI_DIVIDER);
      ObjectSetInteger(0,name,OBJPROP_BORDER_TYPE,BORDER_FLAT);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
      ObjectSetInteger(0,name,OBJPROP_ZORDER,301);
     }

   void RefreshCell(const int index)
     {
      string name=CellName(index);
      ObjectSetString(0,name,OBJPROP_TEXT,m_enabled[index] ? "ON" : "OFF");
      ObjectSetInteger(0,name,OBJPROP_BGCOLOR,m_enabled[index] ? CS_UI_ACTIVE : CS_UI_FACE);
      ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,CS_UI_BORDER);
      ObjectSetInteger(0,name,OBJPROP_COLOR,m_enabled[index] ? clrWhite : CS_UI_MUTED);
     }

   void RefreshStatus()
     {
      if(m_collapsed)
        {
         ChartRedraw();
         return;
        }
      int active=0;
      for(int i=0;i<m_count;i++)
         if(m_enabled[i]) active++;
      ObjectSetString(0,m_ui_prefix+"Status",OBJPROP_TEXT,
                      StringFormat("%d/%d charts active | %d alerts | %s",
                                   active,m_count,m_alert_count,m_status));
      ChartRedraw();
     }

   bool CombinationExists(const string symbol,const ENUM_TIMEFRAMES period) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol && m_periods[i]==period) return true;
      return false;
     }

   string OpenChartsFingerprint() const
     {
      string result="";
      long chart_id=ChartFirst();
      int visited=0;
      while(chart_id>=0 && visited<m_max_open_charts)
        {
         string symbol=ChartSymbol(chart_id);
         ENUM_TIMEFRAMES period=ChartPeriod(chart_id);
         if(symbol!="") result+=symbol+"|"+IntegerToString((int)period)+";";
         chart_id=ChartNext(chart_id);
         visited++;
        }
      return result;
     }

   void LoadOpenCharts()
     {
      ArrayResize(m_symbols,0);
      ArrayResize(m_periods,0);
      m_count=0;
      long chart_id=ChartFirst();
      int visited=0;
      while(chart_id>=0 && visited<m_max_open_charts)
        {
         string symbol=ChartSymbol(chart_id);
         ENUM_TIMEFRAMES period=ChartPeriod(chart_id);
         if(symbol!="" && !CombinationExists(symbol,period))
           {
            ArrayResize(m_symbols,m_count+1);
            ArrayResize(m_periods,m_count+1);
            m_symbols[m_count]=symbol;
            m_periods[m_count]=period;
            SymbolSelect(symbol,true);
            m_count++;
           }
         chart_id=ChartNext(chart_id);
         visited++;
        }

      ArrayResize(m_enabled,m_count);
      ArrayResize(m_last_bar,m_count);
      ArrayResize(m_last_result,m_count);
      for(int i=0;i<m_count;i++)
        {
         string key=StateKey(i,"enabled");
         m_enabled[i]=GlobalVariableCheck(key) ? (GlobalVariableGet(key)>0.5) : true;
         m_last_bar[i]=0;
         m_last_result[i]="";
        }
     }

   bool LoadRates(const string symbol,const ENUM_TIMEFRAMES period,MqlRates &bar)
     {
      MqlRates rates[1];
      ResetLastError();
      if(CopyRates(symbol,period,1,1,rates)!=1) return false;
      bar=rates[0];
      return (bar.time>0 && bar.high>bar.low);
     }

   int PinWickSide(const MqlRates &bar) const
     {
      double range=bar.high-bar.low;
      if(range<=0.0) return 0;
      double body=MathAbs(bar.close-bar.open);
      double safe_body=MathMax(body,range*0.02);
      double upper=bar.high-MathMax(bar.open,bar.close);
      double lower=MathMin(bar.open,bar.close)-bar.low;
      bool upper_pin=(upper>=safe_body*m_min_wick_body &&
                      upper/range>=m_min_wick_range &&
                      lower/range<=m_max_opposite_range &&
                      MathMax(bar.open,bar.close)<=bar.low+range*0.40);
      bool lower_pin=(lower>=safe_body*m_min_wick_body &&
                      lower/range>=m_min_wick_range &&
                      upper/range<=m_max_opposite_range &&
                      MathMin(bar.open,bar.close)>=bar.low+range*0.60);
      if(upper_pin && lower_pin) return (upper>=lower ? -1 : 1);
      if(lower_pin) return 1;
      if(upper_pin) return -1;
      return 0;
     }

   // The rejection wick: lower tail for a bullish pin, upper head for a bearish
   // pin. Direction follows the wick side, not the candle colour, because a
   // rejection candle can close either way.
   double DominantWick(const MqlRates &bar,const int side) const
     {
      if(side>0) return MathMin(bar.open,bar.close)-bar.low;   // lower tail
      if(side<0) return bar.high-MathMax(bar.open,bar.close);  // upper head
      return 0.0;
     }

   // Average full range of the recent lookback candles (those before `index`).
   double RecentAvgRange(const MqlRates &rates[],const int index,const int total) const
     {
      double sum=0.0;
      int n=0;
      for(int i=index+1;i<total && n<m_pin_range_lookback;i++,n++)
         sum+=(rates[i].high-rates[i].low);
      return (n>0 ? sum/n : 0.0);
     }

   // Accept a pin only when its rejection wick is long relative to the recent
   // average candle range. This marks genuine long-tail/long-head rejections
   // anywhere, while ignoring small pin shapes sitting inside consolidation.
   bool PinIsSignificant(const MqlRates &rates[],const int index,const int total) const
     {
      int side=PinWickSide(rates[index]);
      if(side==0) return false;
      double avg=RecentAvgRange(rates,index,total);
      if(avg<=0.0) return false;
      return DominantWick(rates[index],side)>=m_min_wick_factor*avg;
     }

   bool LivePinIsSignificant(const string symbol,const ENUM_TIMEFRAMES period) const
     {
      MqlRates rates[];
      ArraySetAsSeries(rates,true);
      int copied=CopyRates(symbol,period,1,m_pin_range_lookback+1,rates);
      if(copied<=1) return false;
      return PinIsSignificant(rates,0,copied);
     }

   void DrawPinMarker(const MqlRates &bar,const int direction)
     {
      string name=m_prefix+"MARK_"+IntegerToString((long)bar.time);
      if(ObjectFind(0,name)>=0) return;
      if(!ObjectCreate(0,name,OBJ_TREND,0,bar.time,bar.low,bar.time,bar.high)) return;
      ObjectSetInteger(0,name,OBJPROP_COLOR,direction>0 ? clrDeepSkyBlue : clrYellow);
      ObjectSetInteger(0,name,OBJPROP_WIDTH,2);
      ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_SOLID);
      ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);
      ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
      ObjectSetInteger(0,name,OBJPROP_ZORDER,80);
     }

   // A doji / indecision candle: the body is a small fraction of the full range,
   // so neither side closed with conviction. Classification is geometry-only and
   // independent of candle colour. A valid pin always wins over a doji marker.
   bool IsDoji(const MqlRates &bar) const
     {
      double range=bar.high-bar.low;
      if(range<=0.0) return false;
      double body=MathAbs(bar.close-bar.open);
      return (body/range<=m_max_doji_body_range);
     }

   // A thin one-pixel orange low-to-high line marking an indecision candle.
   void DrawDojiMarker(const MqlRates &bar)
     {
      string name=m_prefix+"DOJI_"+IntegerToString((long)bar.time);
      if(ObjectFind(0,name)>=0) return;
      if(!ObjectCreate(0,name,OBJ_TREND,0,bar.time,bar.low,bar.time,bar.high)) return;
      ObjectSetInteger(0,name,OBJPROP_COLOR,clrOrange);
      ObjectSetInteger(0,name,OBJPROP_WIDTH,1);
      ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_SOLID);
      ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);
      ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
      ObjectSetInteger(0,name,OBJPROP_ZORDER,79);
     }

   void RefreshChartHighlights()
     {
      datetime latest=(datetime)iTime(_Symbol,_Period,1);
      if(latest<=0) return;
      if(m_highlight_symbol==_Symbol && m_highlight_period==(ENUM_TIMEFRAMES)_Period &&
         m_highlight_last_bar==latest) return;
      ObjectsDeleteAll(0,m_prefix+"MARK_");
      ObjectsDeleteAll(0,m_prefix+"DOJI_");
      // Clear any trap/engulfing markers drawn by earlier versions still on the
      // chart. That pattern has been removed for being too noisy in a range.
      ObjectsDeleteAll(0,m_prefix+"PATTERN_");
      MqlRates rates[];
      ArraySetAsSeries(rates,true);
      int copied=CopyRates(_Symbol,_Period,1,m_highlight_bars,rates);
      for(int i=0;i<copied;i++)
        {
         // Mark a pin only when its rejection wick is long vs the recent range.
         // Direction follows the wick side: long lower tail = bullish rejection,
         // long upper head = bearish rejection.
         int side=PinWickSide(rates[i]);
         if(side!=0 && PinIsSignificant(rates,i,copied))
           {
            DrawPinMarker(rates[i],side);
            continue;
           }
         // A valid pin takes priority; only otherwise mark an indecision doji.
         if(IsDoji(rates[i]))
            DrawDojiMarker(rates[i]);
        }
      m_highlight_symbol=_Symbol;
      m_highlight_period=(ENUM_TIMEFRAMES)_Period;
      m_highlight_last_bar=latest;
      // MT5 stacks foreground objects by creation order (z-order only governs
      // click priority), so markers drawn just now would sit on top of the
      // panel. Recreate the board last to keep it an opaque layer above every
      // chart drawing. This runs only when markers actually change, not per tick.
      BuildBoard();
     }

   void SendPinAlert(const int index,const MqlRates &bar,const int direction)
     {
      string side=(direction>0 ? "Bullish" : "Bearish");
      string message=StringFormat("[%s %s] %s Pin Bar closed at %s",
                                  m_symbols[index],PeriodName(m_periods[index]),side,
                                  TimeToString(bar.time,TIME_DATE|TIME_MINUTES));
      if(m_popup) Alert(message);
      if(m_sound) PlaySound("alert.wav");
      if(m_push && !SendNotification(message))
         PrintFormat("CandleScanner push notification failed. Error %d",GetLastError());
      m_alert_count++;
      m_status=side+" "+m_symbols[index]+" "+PeriodName(m_periods[index]);
      Print(message);
     }

   void ScanCell(const int index)
     {
      if(!m_enabled[index]) return;
      MqlRates bar;
      if(!LoadRates(m_symbols[index],m_periods[index],bar))
        {
         m_last_result[index]="No data";
         return;
        }
      if(m_last_bar[index]==0)
        {
         double saved=GlobalVariableCheck(StateKey(index,"bar"))
                      ? GlobalVariableGet(StateKey(index,"bar")) : 0.0;
         m_last_bar[index]=(datetime)saved;
         if(m_last_bar[index]==0)
           {
            m_last_bar[index]=bar.time;
            GlobalVariableSet(StateKey(index,"bar"),(double)bar.time);
            m_last_result[index]="Watching";
            return;
           }
        }
      if(bar.time<=m_last_bar[index]) return;
      m_last_bar[index]=bar.time;
      GlobalVariableSet(StateKey(index,"bar"),(double)bar.time);
      int side=PinWickSide(bar);
      if(side!=0 && !LivePinIsSignificant(m_symbols[index],m_periods[index]))
         side=0;
      m_last_result[index]=(side==0 ? "No pin" : (side>0 ? "Bullish" : "Bearish"));
      if(side!=0) SendPinAlert(index,bar,side);
     }

   void BuildBoard()
     {
      ObjectsDeleteAll(0,m_ui_prefix);

      const int panel_left=10;
      const int panel_top=25;
      const int pad=12;          // inner left/right padding
      const int row_h=24;        // compact native row pitch
      const int cell_w=50;       // ON/OFF toggle width
      const int cell_h=20;

      if(m_collapsed)
        {
         string small_panel=m_ui_prefix+"Panel";
         ObjectCreate(0,small_panel,OBJ_RECTANGLE_LABEL,0,0,0);
         ObjectSetInteger(0,small_panel,OBJPROP_CORNER,CORNER_LEFT_UPPER);
         ObjectSetInteger(0,small_panel,OBJPROP_XDISTANCE,panel_left);
         ObjectSetInteger(0,small_panel,OBJPROP_YDISTANCE,panel_top);
         ObjectSetInteger(0,small_panel,OBJPROP_XSIZE,40);
         ObjectSetInteger(0,small_panel,OBJPROP_YSIZE,30);
         ObjectSetInteger(0,small_panel,OBJPROP_BGCOLOR,CS_UI_PANEL);
         ObjectSetInteger(0,small_panel,OBJPROP_BORDER_COLOR,CS_UI_BORDER);
         ObjectSetInteger(0,small_panel,OBJPROP_BACK,false);
         ObjectSetInteger(0,small_panel,OBJPROP_ZORDER,300);
         ObjectSetInteger(0,small_panel,OBJPROP_SELECTABLE,false);
         ObjectSetInteger(0,small_panel,OBJPROP_HIDDEN,true);
         MakeButton(m_ui_prefix+"Toggle",">",panel_left+5,panel_top+5,30,20);
         ChartRedraw();
         return;
        }

      int page_count=MathMax(1,(m_count+m_page_size-1)/m_page_size);
      if(m_page>=page_count) m_page=page_count-1;
      int first=m_page*m_page_size;
      int visible_rows=MathMin(m_page_size,m_count-first);

      const int panel_width=224;
      const int inner_width=panel_width-pad*2;        // 200
      const int cell_x=panel_left+panel_width-pad-cell_w;

      // Vertical rhythm, measured from the panel top.
      int header_y   = panel_top+8;     // title / toggle band
      int section_y  = panel_top+32;    // "OPEN CHARTS n" caption
      int div1_y     = panel_top+48;
      int rows_y     = panel_top+56;    // first pair row
      int rows_end   = rows_y+visible_rows*row_h;
      int div2_y     = rows_end+6;
      int footer_y   = div2_y+10;       // pager buttons
      int div3_y     = footer_y+cell_h+8;
      int status_y   = div3_y+8;
      int panel_height=(status_y+18)-panel_top;

      string panel=m_ui_prefix+"Panel";
      ObjectCreate(0,panel,OBJ_RECTANGLE_LABEL,0,0,0);
      ObjectSetInteger(0,panel,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,panel,OBJPROP_XDISTANCE,panel_left);
      ObjectSetInteger(0,panel,OBJPROP_YDISTANCE,panel_top);
      ObjectSetInteger(0,panel,OBJPROP_XSIZE,panel_width);
      ObjectSetInteger(0,panel,OBJPROP_YSIZE,panel_height);
      ObjectSetInteger(0,panel,OBJPROP_BGCOLOR,CS_UI_PANEL);
      ObjectSetInteger(0,panel,OBJPROP_BORDER_COLOR,CS_UI_BORDER);
      ObjectSetInteger(0,panel,OBJPROP_BACK,false);
      ObjectSetInteger(0,panel,OBJPROP_ZORDER,300);
      ObjectSetInteger(0,panel,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,panel,OBJPROP_HIDDEN,true);

      // Header: collapse control on the left, then the title.
      MakeButton(m_ui_prefix+"Toggle","<",panel_left+pad,header_y,22,20);
      MakeLabel("Title","CANDLE SCANNER",panel_left+pad+30,header_y+4,CS_UI_TEXT,9);
      MakeLabel("Section",StringFormat("OPEN CHARTS  %d",m_count),
                panel_left+pad,section_y,CS_UI_MUTED,7);
      MakeDivider("Div1",panel_left+pad,div1_y,inner_width);

      for(int slot=0;slot<visible_rows;slot++)
        {
         int i=first+slot;
         int y=rows_y+slot*row_h;
         MakeLabel("Pair_"+IntegerToString(i),
                   m_symbols[i]+"  "+PeriodName(m_periods[i]),
                   panel_left+pad,y+5,CS_UI_TEXT,9);
         MakeButton(CellName(i),"OFF",cell_x,y+1,cell_w,cell_h);
         RefreshCell(i);
        }

      MakeDivider("Div2",panel_left+pad,div2_y,inner_width);
      MakeButton(m_ui_prefix+"Prev","<",panel_left+pad,footer_y,30,cell_h);
      MakeLabel("Page",StringFormat("PAGE %d / %d",m_page+1,page_count),
                panel_left+panel_width/2-26,footer_y+5,CS_UI_MUTED,8);
      MakeButton(m_ui_prefix+"Next",">",cell_x+cell_w-30,footer_y,30,cell_h);
      MakeDivider("Div3",panel_left+pad,div3_y,inner_width);
      MakeLabel("Status","Starting...",panel_left+pad,status_y,CS_UI_MUTED,8);
     }

   void RefreshOpenCharts()
     {
      string fingerprint=OpenChartsFingerprint();
      if(fingerprint==m_watch_fingerprint) return;
      m_watch_fingerprint=fingerprint;
      LoadOpenCharts();
      BuildBoard();
      m_status="Open-chart list updated";
     }

public:
                     CandleScannerAgent(const bool popup,const bool sound,const bool push,
                                        const double min_wick_body,
                                        const double min_wick_range,
                                        const double max_opposite_range,
                                        const double max_doji_body_range,
                                        const int pin_range_lookback,
                                        const double min_wick_factor,
                                        const int highlight_bars,
                                        const int page_size,
                                        const int max_open_charts)
     {
      m_prefix="CS_";
      m_ui_prefix="CS_UI_";
      m_popup=popup;
      m_sound=sound;
      m_push=push;
      m_min_wick_body=MathMax(1.0,min_wick_body);
      m_min_wick_range=MathMin(0.95,MathMax(0.40,min_wick_range));
      m_max_opposite_range=MathMin(0.40,MathMax(0.0,max_opposite_range));
      m_max_doji_body_range=MathMin(0.25,MathMax(0.01,max_doji_body_range));
      m_pin_range_lookback=MathMax(2,pin_range_lookback);
      m_min_wick_factor=MathMax(0.1,min_wick_factor);
      m_highlight_bars=MathMax(20,highlight_bars);
      m_page_size=MathMax(4,page_size);
      m_page=0;
      m_collapsed=false;
      m_max_open_charts=MathMax(1,max_open_charts);
      m_highlight_last_bar=0;
      m_highlight_symbol="";
      m_highlight_period=PERIOD_CURRENT;
      m_watch_fingerprint="";
      m_count=0;
      m_alert_count=0;
      m_status="Watching closed candles";
     }

   string Name() const override { return "CandleScanner"; }

   bool OnInit(Context *ctx) override
     {
      string collapse_key="BS_CANDLE.UI.COLLAPSED";
      m_collapsed=GlobalVariableCheck(collapse_key) && GlobalVariableGet(collapse_key)>0.5;
      RefreshOpenCharts();
      if(m_count<=0) return false;
      OnTimer();
      return true;
     }

   void OnTimer()
     {
      RefreshOpenCharts();
      for(int i=0;i<m_count;i++) ScanCell(i);
      RefreshChartHighlights();
      RefreshStatus();
     }

   void OnTick(Context *ctx) override { }

   void OnChartEvt(Context *ctx,const int id,const long &lp,
                   const double &dp,const string &sp) override
     {
      if(id!=CHARTEVENT_OBJECT_CLICK) return;
      if(sp==m_ui_prefix+"Toggle")
        {
         m_collapsed=!m_collapsed;
         GlobalVariableSet("BS_CANDLE.UI.COLLAPSED",m_collapsed ? 1.0 : 0.0);
         ObjectSetInteger(0,sp,OBJPROP_STATE,false);
         BuildBoard();
         if(!m_collapsed) RefreshStatus();
         return;
        }
      if(sp==m_ui_prefix+"Prev" || sp==m_ui_prefix+"Next")
        {
         int page_count=MathMax(1,(m_count+m_page_size-1)/m_page_size);
         if(sp==m_ui_prefix+"Prev" && m_page>0) m_page--;
         if(sp==m_ui_prefix+"Next" && m_page+1<page_count) m_page++;
         ObjectSetInteger(0,sp,OBJPROP_STATE,false);
         BuildBoard();
         RefreshStatus();
         return;
        }
      if(StringFind(sp,m_ui_prefix+"Cell_")!=0) return;
      for(int i=0;i<m_count;i++)
         if(sp==CellName(i))
           {
            m_enabled[i]=!m_enabled[i];
            GlobalVariableSet(StateKey(i,"enabled"),m_enabled[i] ? 1.0 : 0.0);
            if(m_enabled[i]) m_last_bar[i]=0;
            ObjectSetInteger(0,sp,OBJPROP_STATE,false);
            RefreshCell(i);
            m_status=m_enabled[i] ? "Enabled" : "Disabled";
            OnTimer();
            return;
           }
     }

   void OnDeinit(Context *ctx) override
     {
      ObjectsDeleteAll(0,m_prefix);
      ChartRedraw();
     }
  };

#endif
