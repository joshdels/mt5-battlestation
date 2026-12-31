//+------------------------------------------------------------------+
//| SimpleRiskPanel.mq5                                              |
//| A beginner-friendly MT5 risk panel and draggable R:R tool.       |
//|                                                                  |
//| IMPORTANT: "Risk" means the planned loss if Stop Loss is hit.   |
//| It is NOT margin, position value, or guaranteed maximum loss.    |
//| Slippage, gaps, commissions, and swaps can change the real loss. |
//+------------------------------------------------------------------+
#property copyright "MT5 Battlestation"
#property version   "1.32"
#property strict

#include <Trade/Trade.mqh>
#include <Battlestation/Agents/RiskManagement/RiskManagementAgent.mqh>

// These inputs appear when you attach the EA to a chart.
input double InpRiskPercent = 1.0;       // Starting risk: % of balance
input double InpRiskMoney   = 100.0;     // Starting fixed-money risk
input double InpStartRR     = 2.0;       // Starting target: 2R
input bool   InpUseBalance  = true;      // true=balance, false=equity
input ulong  InpMagic       = 26011201;  // Identifies this EA's orders
input int    InpDeviation   = 20;        // Market-order slippage in points
input int    InpSpreadWarn  = 25;        // Reserved warning threshold (points)
input int    InpSpreadHigh  = 50;        // Red spread threshold (points)
input bool   InpSpreadComp  = true;      // SL = wick + live spread; TP compensates it
input int    InpMaxTradesPerDay = 2;     // Max NEW trades per day (0 = no limit)

//--- One trade object is enough for all market and pending orders.
CTrade trade;

//--- Chart-object names. A unique prefix avoids touching your drawings.
const string PFX       = "SRP_";
const string LINE_E    = "SRP_Entry";
const string LINE_S    = "SRP_Stop";
const string LINE_T    = "SRP_Target";
const string LABEL_E   = "SRP_EntryLabel";
const string LABEL_S   = "SRP_StopLabel";
const string LABEL_T   = "SRP_TargetLabel";
const string EDIT_RISK = "SRP_RiskEdit";
const string EDIT_RR   = "SRP_RREdit";
const string EDIT_MAXTR= "SRP_MaxTradesEdit";
const string PICK_ARROW= "SRP_CandleArrow";
const string CANDLE_NAME="Candle Markers";
const string SESSION_NAME="Session Markers";
// News arrows are their own indicator so the NEWS switch toggles them
// independently of the session lines, exactly like CANDLES and SESSIONS.
const string NEWS_NAME="News Markers";
int candle_handle=INVALID_HANDLE;
int session_handle=INVALID_HANDLE;
int news_handle=INVALID_HANDLE;

//--- MT5-native visual language: light workspace, raised controls, system text.
const color UI_FACE    = C'240,240,240';
const color UI_PANEL   = C'232,232,232';
const color UI_BORDER  = C'128,128,128';
const color UI_TEXT    = C'32,32,32';
const color UI_MUTED   = C'96,96,96';
const color UI_ENTRY   = C'70,70,70';
const color UI_ENTRYLN = C'255,140,0';   // entry PLAN LINE: orange for visibility
const color UI_STOP    = C'220,20,60';
const color UI_TARGET  = C'30,144,255';
//--- Classic Windows dialog group boxes and primary trade buttons.
const color UI_GROUP   = C'236,236,236';   // group-box fill
const color UI_GROUPB  = C'150,150,150';   // group-box border
const color UI_CAPTION = C'10,36,106';     // title-bar band (classic blue)
const color UI_DOCK    = C'68,80,100';     // quiet slate for chart tools
const color UI_ON_BG   = C'222,235,248';  // active chart tool, light blue
const color UI_BUY     = C'30,120,220';    // Buy button (blue)
const color UI_SELL    = C'205,45,55';     // Sell button (red)
const color UI_ARMED   = C'255,140,0';     // armed/confirm state (orange)
const long  UI_Z_PANEL = 1000;
const long  UI_Z_GROUP = 1005;
const long  UI_Z_ITEM  = 1010;

//--- Small state machine for the panel.
bool   use_percent = true;     // percent risk or fixed account-currency risk
bool   is_buy      = true;     // buy plan or sell plan
int    order_mode  = 0;        // 0=Market, 1=Limit, 2=Stop
bool   armed       = false;    // first click arms; second click sends
bool   expanded    = true;     // compact header or full panel
bool   use_take_profit = true; // fixed R:R target or uncapped/no-TP order
bool   saved_chart_foreground = false; // restore the user's chart setting on exit
bool   dock_expanded = true;   // chart tools dock can collapse independently
int    dock_chart_width = -1;  // reposition dock only when chart width changes
datetime panel_bar = 0;        // last bar the panel was raised above markers
bool   picking_sl  = false;    // hover and click a candle to place the stop
bool   picking_entry = false;  // hover and click a candle to place the pending entry
bool   entry_full  = true;     // candle entry level: true=full (nearest extreme), false=50% midpoint
int    hover_shift = -1;
double risk_value  = 1.0;
double desired_rr  = 2.0;
double entry_price = 0.0;
double stop_price  = 0.0;      // the real protective stop sent to the broker
double raw_stop_price = 0.0;   // 1R basis: the stop level BEFORE the spread buffer
double target_price= 0.0;
bool   spread_comp = true;     // mirrors InpSpreadComp, loaded in OnInit
// Daily trade guard. The count is read from the ACCOUNT HISTORY (filtered by
// InpMagic), not stored locally, so one cap is shared across every chart and
// instrument running this panel. It rolls over naturally at server midnight
// because the history window starts there. Managing or closing already-open
// positions is never blocked.
int      trades_today = 0;      // cached: this panel's new trades opened today
// Live, saved copy of the daily cap. Seeded from InpMaxTradesPerDay but editable
// in the panel so the guardrail can be tuned without detaching (0 = no limit).
int      max_trades_per_day = 0;

//+------------------------------------------------------------------+
//| Helpers: prices, colors, and object creation                     |
//+------------------------------------------------------------------+
double NPrice(const double p)
  {
   return NormalizeDouble(p,(int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS));
  }

// The current spread expressed as a price distance (points x point size).
double SpreadPrice()
  {
   return (double)SymbolInfoInteger(_Symbol,SYMBOL_SPREAD)*_Point;
  }

double MidPrice()
  {
   return (SymbolInfoDouble(_Symbol,SYMBOL_BID)+
           SymbolInfoDouble(_Symbol,SYMBOL_ASK))/2.0;
  }

string ModeText()
  {
   if(order_mode==0) return "MARKET";
   if(order_mode==1) return "LIMIT";
   return "STOP";
  }

// A label is read-only text positioned inside the panel.
void MakeLabel(const string id,const string text,const int x,const int y,
               const color clr=C'0,0,0',const int size=9)
  {
   string name=PFX+id;
   ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,size);
   ObjectSetString(0,name,OBJPROP_FONT,"Tahoma");
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,UI_Z_ITEM);
  }

// A button is handled later in OnChartEvent().
void MakeButton(const string id,const string text,const int x,const int y,
                const int w,const int h)
  {
   string name=PFX+id;
   ObjectCreate(0,name,OBJ_BUTTON,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,h);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,UI_FACE);
   ObjectSetInteger(0,name,OBJPROP_COLOR,UI_TEXT);
   ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,UI_BORDER);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,9);
   ObjectSetString(0,name,OBJPROP_FONT,"Tahoma");
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,UI_Z_ITEM);
  }

// Tiny native chart square used as an icon beside a tool's text state.
void MakeStatusMark(const string id)
  {
   string name=PFX+id;
   ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,7);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,7);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,UI_MUTED);
   ObjectSetInteger(0,name,OBJPROP_COLOR,UI_MUTED);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,UI_Z_GROUP);
  }

// Editable text fields let you type risk and desired R:R.
void MakeEdit(const string name,const string text,const int x,const int y,
              const int w,const int h)
  {
   ObjectCreate(0,name,OBJ_EDIT,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,h);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,clrWhite);
   ObjectSetInteger(0,name,OBJPROP_COLOR,UI_TEXT);
   ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,UI_BORDER);
   ObjectSetInteger(0,name,OBJPROP_ALIGN,ALIGN_CENTER);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,9);
   ObjectSetString(0,name,OBJPROP_FONT,"Tahoma");
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,UI_Z_ITEM);
  }

// Horizontal lines are intentionally selectable and draggable.
void MakeLine(const string name,const double price,const color clr,
              const ENUM_LINE_STYLE style)
  {
   ObjectCreate(0,name,OBJ_HLINE,0,0,NPrice(price));
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_STYLE,style);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,2);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,true);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,false);
   // Price-plan drawings stay behind the opaque panel while remaining
   // selectable on the chart outside it.
   ObjectSetInteger(0,name,OBJPROP_BACK,true);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,10);
  }

void MakeLineLabel(const string name,const color clr)
  {
   ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_LEFT_LOWER);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,8);
   ObjectSetString(0,name,OBJPROP_FONT,"Tahoma");
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,11);
  }

void PositionLineLabel(const string name,const double price,const string text)
  {
   int px=0,py=0;
   datetime now=iTime(_Symbol,_Period,0);
   if(!ChartTimePriceToXY(0,0,now,price,px,py)) return;
   int width=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS,0);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,MathMax(10,width-138));
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,MathMax(12,py-2));
   ObjectSetString(0,name,OBJPROP_TEXT,text);
  }

void UpdateLineLabels()
  {
   PositionLineLabel(LABEL_E,entry_price,"ENTRY  0R");
   PositionLineLabel(LABEL_S,stop_price,"SL  -1R");
   if(use_take_profit)
      PositionLineLabel(LABEL_T,target_price,StringFormat("TP  +%.2fR",CurrentRR()));
  }

void MakeDivider(const string id,const int y)
  {
   string name=PFX+id;
   ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,22);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,276);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,1);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,C'180,180,180');
   ObjectSetInteger(0,name,OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,UI_Z_ITEM);
  }

// A titled group box in the classic Windows dialog style: a bordered frame
// with a caption at its top-left. Controls are created afterwards so they
// stack above the frame (MT5 draws foreground objects in creation order).
void MakeGroup(const string id,const string title,const int x,const int y,
               const int w,const int h)
  {
   string name=PFX+id;
   ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,h);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,UI_GROUP);
   ObjectSetInteger(0,name,OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetInteger(0,name,OBJPROP_COLOR,UI_GROUPB);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,UI_Z_GROUP);
   MakeLabel(id+"_T",title,x+8,y+5,UI_MUTED,7);
  }

//+------------------------------------------------------------------+
//| Risk engine                                                      |
//+------------------------------------------------------------------+
double RiskMoney()
  {
   if(!use_percent) return risk_value;
   double base=AccountInfoDouble(InpUseBalance ? ACCOUNT_BALANCE : ACCOUNT_EQUITY);
   return base*risk_value/100.0;
  }

// Return how much ONE LOT is expected to lose from entry to stop.
// OrderCalcProfit is safer than hand-written pip math: it knows the current
// symbol's contract size, tick value, and account-currency conversion.
double LossForOneLot(const double entry,const double stop)
  {
   double result=0.0;
   ENUM_ORDER_TYPE type=is_buy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   if(!OrderCalcProfit(type,_Symbol,1.0,entry,stop,result)) return 0.0;
   return MathAbs(result);
  }

int VolumeDigits(const double step)
  {
   int d=0;
   double n=step;
   while(d<8 && MathAbs(n-MathRound(n))>0.00000001)
     { n*=10.0; d++; }
   return d;
  }

// Risk money / loss for one lot = raw lot size.
// Always round DOWN so rounding cannot knowingly increase planned risk.
double CalculateLots(const double entry,const double stop)
  {
   double loss1=LossForOneLot(entry,stop);
   double step =SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double minv =SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   double maxv =SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
   if(loss1<=0.0 || step<=0.0 || RiskMoney()<=0.0) return 0.0;

   double lots=MathFloor((RiskMoney()/loss1)/step+0.000000001)*step;
   lots=MathMin(lots,maxv);

   // Do NOT force the broker minimum. If 0.01 lots risks too much, returning
   // zero and refusing the trade is the honest/safe behavior.
   if(lots<minv) return 0.0;
   return NormalizeDouble(lots,VolumeDigits(step));
  }

// R:R measured on the RAW risk (entry to the wick, before the spread buffer).
// The spread added to the target is a cost, not reward, so it is removed here —
// this is the exact inverse of PutTargetAtRR(), so the typed and shown R:R match.
double CurrentRR()
  {
   double rawR=MathAbs(entry_price-raw_stop_price);
   if(rawR<=0.0) return 0.0;
   double comp=spread_comp ? SpreadPrice() : 0.0;
   double reward=MathAbs(target_price-entry_price)-comp;
   if(reward<0.0) reward=0.0;
   return reward/rawR;
  }

// Sum the loss at each open position's SL. Positions without an SL are shown
// separately because their downside is not bounded by a stop price.
double OpenPositionRisk(int &without_sl)
  {
   double total=0.0;
   without_sl=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket)) continue;
      double sl=PositionGetDouble(POSITION_SL);
      if(sl<=0.0) { without_sl++; continue; }
      double open=PositionGetDouble(POSITION_PRICE_OPEN);
      double volume=PositionGetDouble(POSITION_VOLUME);
      string symbol=PositionGetString(POSITION_SYMBOL);
      ENUM_POSITION_TYPE ptype=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      ENUM_ORDER_TYPE otype=(ptype==POSITION_TYPE_BUY ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
      double result=0.0;
      if(OrderCalcProfit(otype,symbol,volume,open,sl,result) && result<0.0)
         total+=MathAbs(result);
     }
   return total;
  }

//+------------------------------------------------------------------+
//| Daily trade limit                                                |
//+------------------------------------------------------------------+
// Server midnight for "today". Using TimeTradeServer keeps the trading day
// aligned with the broker's day (and the candles MT5 draws), not the PC clock.
datetime ServerDayStart()
  {
   MqlDateTime dt;
   TimeToStruct(TimeTradeServer(),dt);
   dt.hour=0; dt.min=0; dt.sec=0;
   return StructToTime(dt);
  }

// Count this panel's NEW trades opened since server midnight, read live from the
// account history plus the open-orders list. Filtering by InpMagic makes the
// tally ACCOUNT-WIDE and shared across every chart/instrument running the panel,
// instead of the old per-chart stored counter. Two sources are summed:
//   - position-opening deals today (a market fill or a pending that triggered);
//   - pending orders still waiting that were placed today.
// A pending is never double-counted: once it fills it leaves the orders list and
// appears instead as an entry deal. Cancelled pendings leave no trace, so they
// correctly do not count. Result is cached in trades_today for cheap reads.
int RecountTradesToday()
  {
   datetime from=ServerDayStart();
   int count=0;
   if(HistorySelect(from,TimeTradeServer()+1))
     {
      int deals=HistoryDealsTotal();
      for(int i=0;i<deals;i++)
        {
         ulong ticket=HistoryDealGetTicket(i);
         if(ticket==0) continue;
         if((long)HistoryDealGetInteger(ticket,DEAL_MAGIC)!=(long)InpMagic) continue;
         if((ENUM_DEAL_ENTRY)HistoryDealGetInteger(ticket,DEAL_ENTRY)!=DEAL_ENTRY_IN) continue;
         ENUM_DEAL_TYPE dt=(ENUM_DEAL_TYPE)HistoryDealGetInteger(ticket,DEAL_TYPE);
         if(dt!=DEAL_TYPE_BUY && dt!=DEAL_TYPE_SELL) continue;
         count++;
        }
     }
   for(int i=OrdersTotal()-1;i>=0;i--)
     {
      ulong ticket=OrderGetTicket(i);
      if(ticket==0) continue;
      if((long)OrderGetInteger(ORDER_MAGIC)!=(long)InpMagic) continue;
      if((datetime)OrderGetInteger(ORDER_TIME_SETUP)>=from) count++;
     }
   trades_today=count;
   return count;
  }

// True when today's new-trade cap is reached. Zero cap disables the guard.
// Reads the cached count; callers that must be exact (arm/execute) recount first.
bool TradeLimitReached()
  {
   if(max_trades_per_day<=0) return false;
   return trades_today>=max_trades_per_day;
  }

//+------------------------------------------------------------------+
//| Line logic                                                       |
//+------------------------------------------------------------------+
// Target = (RR x raw risk) + one live spread. The raw risk is measured to the
// wick, not the spread-padded stop, so a "3R" plan targets 3x the pattern's risk
// and then clears the spread you pay to exit. Uses the live spread each call, so
// it stays correct when picking a candle, dragging, or editing the R:R.
void PutTargetAtRR()
  {
   if(!use_take_profit) return;
   double rawR=MathAbs(entry_price-raw_stop_price);
   double comp=spread_comp ? SpreadPrice() : 0.0;
   double distance=rawR*desired_rr+comp;
   target_price=NPrice(is_buy ? entry_price+distance
                              : entry_price-distance);
   ObjectSetDouble(0,LINE_T,OBJPROP_PRICE,target_price);
  }

void ResetLines()
  {
   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   double mid=(ask+bid)/2.0;
   double span=(ChartGetDouble(0,CHART_PRICE_MAX)-ChartGetDouble(0,CHART_PRICE_MIN));
   if(span<=0.0) span=mid*0.01;
   double gap=MathMax(span*0.06,(double)SymbolInfoInteger(_Symbol,SYMBOL_SPREAD)*_Point*2.0);
   if(order_mode==0) entry_price=NPrice(is_buy ? ask : bid);
   else if(order_mode==1) entry_price=NPrice(is_buy ? ask-gap : bid+gap);
   else entry_price=NPrice(is_buy ? ask+gap : bid-gap);
   stop_price=NPrice(is_buy ? entry_price-gap : entry_price+gap);
   raw_stop_price=stop_price; // a default stop is not padded, so 1R = full stop
   PutTargetAtRR();
   ObjectSetDouble(0,LINE_E,OBJPROP_PRICE,entry_price);
   ObjectSetDouble(0,LINE_S,OBJPROP_PRICE,stop_price);
   ObjectSetDouble(0,LINE_T,OBJPROP_PRICE,target_price);
   armed=false;
   SavePlanState();
  }

void CancelCandlePick()
  {
   picking_sl=false;
   hover_shift=-1;
   ObjectDelete(0,PICK_ARROW);
   SetText("PickSL","PICK SL");
  }

void CancelEntryPick()
  {
   picking_entry=false;
   hover_shift=-1;
   ObjectDelete(0,PICK_ARROW);
   SetText("PickEntry","PICK ENTRY");
  }

// Where a picked candle places the pending entry.
//  - LIMIT: FULL = the candle edge nearest current price; 50% = the midpoint.
//  - STOP : always the breakout edge in the trade direction (Buy Stop = high,
//           Sell Stop = low). The FULL/50% choice does not apply to stops.
// Then one live spread is added for BUYS: the chart candle is drawn from Bid, but
// a buy fills on the Ask (one spread higher), so lifting a buy entry by the spread
// makes it trigger when the drawn candle level is actually touched. Sells fill on
// the Bid the candle already shows, so their entry is left exact.
double CandleEntryLevel(const int shift)
  {
   double high=iHigh(_Symbol,_Period,shift);
   double low =iLow(_Symbol,_Period,shift);
   double raw;
   if(order_mode==2)                 // Stop: breakout edge
      raw=is_buy ? high : low;
   else if(!entry_full)              // Limit: 50% midpoint
      raw=(high+low)/2.0;
   else                              // Limit: FULL = edge nearest price
     {
      double price=MidPrice();
      raw=(MathAbs(high-price)<=MathAbs(low-price)) ? high : low;
     }
   return is_buy ? raw+SpreadPrice() : raw;
  }

// Status prompt shown while a candle is being picked for the entry.
string EntryPickPrompt()
  {
   if(order_mode==2)
      return is_buy ? "Click a candle: Buy Stop high, SL below low"
                    : "Click a candle: Sell Stop low, SL above high";
   return entry_full ? "Click a candle: entry at edge, SL beyond wick"
                     : "Click a candle: entry at 50%, SL beyond wick";
  }

void HighlightCandle(const int shift)
  {
   if(shift<0 || shift>=Bars(_Symbol,_Period)) return;
   datetime left=iTime(_Symbol,_Period,shift);
   int seconds=PeriodSeconds(_Period);
   datetime right=(shift>0 ? iTime(_Symbol,_Period,shift-1) : left+seconds);
   double high=iHigh(_Symbol,_Period,shift);
   double low=iLow(_Symbol,_Period,shift);
   // Direction cue: BUY points upward from below the candle; SELL points
   // downward from above it. Wingdings 233/234 are MT5's native arrows.
   datetime center=left+(right-left)/2;
   double spread_gap=(double)SymbolInfoInteger(_Symbol,SYMBOL_SPREAD)*_Point*2.0;
   double arrow_gap=MathMax((high-low)*0.15,MathMax(spread_gap,5.0*_Point));
   double arrow_price;
   int    arrow_code;
   if(picking_entry)
     {
      // Mark the candle from just outside a wick tip (+ spacing) so the arrow never
      // sits on the body. A Buy/Sell Stop marks the breakout wick; a Limit marks
      // the wick nearest price (its FULL edge, and the side the 50% leans toward).
      bool high_side=(order_mode==2) ? is_buy
                     : (MathAbs(high-MidPrice())<=MathAbs(low-MidPrice()));
      arrow_price=high_side ? high+arrow_gap : low-arrow_gap;
      arrow_code =high_side ? 234 : 233; // point down onto the high / up onto the low
     }
   else
     {
      arrow_price=is_buy ? low-arrow_gap : high+arrow_gap;
      arrow_code =is_buy ? 233 : 234;
     }
   if(ObjectFind(0,PICK_ARROW)<0)
      ObjectCreate(0,PICK_ARROW,OBJ_ARROW,0,center,arrow_price);
   else ObjectMove(0,PICK_ARROW,0,center,arrow_price);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_ARROWCODE,arrow_code);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_COLOR,clrBlack);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_WIDTH,2);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_BACK,true);
  }

// Set the protective stop from a candle's protecting wick (Buy = below the low,
// Sell = above the high) with one live spread of buffer. Shared by PICK SL and by
// the Stop-breakout entry pick so both place the stop identically.
void SetStopFromCandle(const int shift)
  {
   double wick=is_buy ? iLow(_Symbol,_Period,shift)
                      : iHigh(_Symbol,_Period,shift);
   double buffer=SpreadPrice();
   // The real stop always sits one live spread beyond the wick so ordinary
   // spread widening does not clip it.
   stop_price=NPrice(is_buy ? wick-buffer : wick+buffer);
   // With compensation on, 1R is the raw wick distance (spread excluded from the
   // reward multiple); otherwise 1R is the padded stop, matching older behaviour.
   raw_stop_price=NPrice(spread_comp ? wick : stop_price);
   ObjectSetDouble(0,LINE_S,OBJPROP_PRICE,stop_price);
  }

void ApplyCandleStop(const int shift)
  {
   SetStopFromCandle(shift);
   PutTargetAtRR();
   CancelCandlePick();
   SavePlanState();
   Disarm(spread_comp ? "SL = wick + spread; TP compensates spread"
                      : "SL set from candle + spread");
  }

// Place a pending entry at a picked candle's level (CandleEntryLevel holds the
// Limit vs Stop rule). The stop is left exactly as it is (PICK SL or the dragged
// red line still own it); only the entry moves. The order keeps the mode the user
// chose (no AutoPendingMode here), so a pick never silently flips Limit<->Stop;
// the target is re-placed at the chosen R:R against the unchanged stop, and
// GeometryIsValid flags an invalid pending side.
void ApplyCandleEntry(const int shift)
  {
   entry_price=NPrice(CandleEntryLevel(shift));
   ObjectSetDouble(0,LINE_E,OBJPROP_PRICE,entry_price);
   // One candle defines the whole trade: the same click that sets the entry also
   // drops the SL beyond the protecting wick (+ spread), for both Limit and Stop.
   // The SL can still be fine-tuned afterwards with PICK SL or the dragged line.
   SetStopFromCandle(shift);
   PutTargetAtRR();
   CancelEntryPick();
   SavePlanState();
   if(order_mode==2)
      Disarm("Stop entry + SL set from candle");
   else
      Disarm(StringFormat("Limit entry + SL from candle (%s)",entry_full ? "full" : "50%"));
  }

bool GeometryIsValid(string &why)
  {
   if(entry_price<=0 || stop_price<=0 || (use_take_profit && target_price<=0))
     { why="Prices must be above zero"; return false; }
   if(is_buy && !(stop_price<entry_price && (!use_take_profit || target_price>entry_price)))
     { why=use_take_profit ? "BUY needs Stop < Entry < Target" : "BUY needs Stop < Entry"; return false; }
   if(!is_buy && !((!use_take_profit || target_price<entry_price) && entry_price<stop_price))
     { why=use_take_profit ? "SELL needs Target < Entry < Stop" : "SELL needs Entry < Stop"; return false; }

   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   if(order_mode==1 && ((is_buy && entry_price>=ask) || (!is_buy && entry_price<=bid)))
     { why=is_buy ? "Buy Limit entry must be below Ask" : "Sell Limit entry must be above Bid"; return false; }
   if(order_mode==2 && ((is_buy && entry_price<=ask) || (!is_buy && entry_price>=bid)))
     { why=is_buy ? "Buy Stop entry must be above Ask" : "Sell Stop entry must be below Bid"; return false; }
   return true;
  }

// Keep the pending order type consistent with where the entry line sits
// relative to the live market. A Sell Limit dragged below the Bid is really a
// Sell Stop, so switch the type automatically instead of rejecting the plan.
// Market mode (0) is never touched.
void AutoPendingMode()
  {
   if(order_mode==0) return;
   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   if(is_buy)
      order_mode=(entry_price<ask) ? 1 : 2; // below Ask = Limit, above = Stop
   else
      order_mode=(entry_price>bid) ? 1 : 2; // above Bid = Limit, below = Stop
  }

//+------------------------------------------------------------------+
//| Panel refresh                                                    |
//+------------------------------------------------------------------+
void SetText(const string id,const string text)
  { ObjectSetString(0,PFX+id,OBJPROP_TEXT,text); }

bool IndicatorAttached(const string short_name)
  {
   for(int i=0;i<ChartIndicatorsTotal(0,0);i++)
      if(ChartIndicatorName(0,0,i)==short_name) return true;
   return false;
  }

void ToggleIndicator(const string short_name,const string path,int &handle)
  {
   if(IndicatorAttached(short_name))
     {
      if(!ChartIndicatorDelete(0,0,short_name))
         PrintFormat("Risk panel: could not remove %s (error %d)",short_name,GetLastError());
      if(handle!=INVALID_HANDLE) { IndicatorRelease(handle); handle=INVALID_HANDLE; }
      return;
     }
   handle=iCustom(_Symbol,_Period,path);
   if(handle==INVALID_HANDLE)
     {
      PrintFormat("Risk panel: could not load %s (error %d)",path,GetLastError());
      return;
     }
   if(!ChartIndicatorAdd(0,0,handle))
     {
      PrintFormat("Risk panel: could not attach %s (error %d)",path,GetLastError());
      IndicatorRelease(handle);
      handle=INVALID_HANDLE;
     }
  }

void RefreshIndicatorButtons()
  {
   bool active[]={IndicatorAttached(CANDLE_NAME),IndicatorAttached(SESSION_NAME),
                  (bool)ChartGetInteger(0,CHART_SHOW_TRADE_HISTORY),
                  IndicatorAttached(NEWS_NAME)};
   string buttons[]={"CandleToggle","SessionToggle","HistoryToggle","NewsToggle"};
   string marks[]={"CandleMark","SessionMark","HistoryMark","NewsMark"};
   string titles[]={"CANDLES","SESSIONS","HISTORY","NEWS"};
   for(int i=0;i<ArraySize(buttons);i++)
     {
      // Four switches share one 320px dock, so the face carries the name only;
      // the color mark and lit background show state, and the tooltip spells it.
      SetText(buttons[i],titles[i]);
      ObjectSetString(0,PFX+buttons[i],OBJPROP_TOOLTIP,
                      titles[i]+(active[i]?": ON (click to turn off)"
                                          :": OFF (click to turn on)"));
      ObjectSetInteger(0,PFX+buttons[i],OBJPROP_BGCOLOR,
                       active[i]?UI_ON_BG:UI_FACE);
      ObjectSetInteger(0,PFX+marks[i],OBJPROP_BGCOLOR,
                       active[i]?UI_BUY:UI_MUTED);
      ObjectSetInteger(0,PFX+marks[i],OBJPROP_COLOR,
                       active[i]?UI_BUY:UI_MUTED);
     }
  }

void SavePanelState()
  {
   RiskManagementAgent::SaveNumber("risk",risk_value);
   RiskManagementAgent::SaveNumber("rr",desired_rr);
   RiskManagementAgent::SaveNumber("percent",use_percent?1.0:0.0);
   RiskManagementAgent::SaveNumber("buy",is_buy?1.0:0.0);
   RiskManagementAgent::SaveNumber("order",order_mode);
   RiskManagementAgent::SaveNumber("expanded",expanded?1.0:0.0);
   RiskManagementAgent::SaveNumber("dockexpanded",dock_expanded?1.0:0.0);
   RiskManagementAgent::SaveNumber("takeprofit",use_take_profit?1.0:0.0);
   RiskManagementAgent::SaveNumber("maxtrades",(double)max_trades_per_day);
   RiskManagementAgent::SaveNumber("entryfull",entry_full?1.0:0.0);
  }

// The risk plan is a set of absolute price levels, so it belongs to the symbol,
// not the timeframe. Keying by symbol only (ChartID is already part of the stored
// key) means switching the chart's period keeps the entry/stop/target you placed
// instead of resetting them.
string PlanField(const string field)
  {
   return "plan."+_Symbol+"."+field;
  }

void SavePlanState()
  {
   if(entry_price<=0.0 || stop_price<=0.0 || (use_take_profit && target_price<=0.0)) return;
   RiskManagementAgent::SaveNumber(PlanField("entry"),entry_price);
   RiskManagementAgent::SaveNumber(PlanField("stop"),stop_price);
   RiskManagementAgent::SaveNumber(PlanField("target"),target_price);
   RiskManagementAgent::SaveNumber(PlanField("rr"),desired_rr);
   RiskManagementAgent::SaveNumber(PlanField("buy"),is_buy?1.0:0.0);
   RiskManagementAgent::SaveNumber(PlanField("order"),(double)order_mode);
  }

bool RestorePlanState()
  {
   double saved_entry=RiskManagementAgent::LoadNumber(PlanField("entry"),-1.0);
   double saved_stop=RiskManagementAgent::LoadNumber(PlanField("stop"),-1.0);
   double saved_target=RiskManagementAgent::LoadNumber(PlanField("target"),-1.0);
   if(saved_entry<=0.0 || saved_stop<=0.0 || (use_take_profit && saved_target<=0.0)) return false;

   bool saved_buy=(RiskManagementAgent::LoadNumber(PlanField("buy"),is_buy?1.0:0.0)>0.5);
   int saved_order=(int)RiskManagementAgent::LoadNumber(PlanField("order"),(double)order_mode);
   if(saved_order<0 || saved_order>2) saved_order=0;
   if((saved_buy && saved_stop>=saved_entry) || (!saved_buy && saved_stop<=saved_entry))
      return false;
   if(use_take_profit && (saved_buy ? saved_target<=saved_entry : saved_target>=saved_entry))
      return false;

   is_buy=saved_buy;
   order_mode=saved_order;
   desired_rr=MathMax(0.1,RiskManagementAgent::LoadNumber(PlanField("rr"),desired_rr));
   entry_price=NPrice(saved_entry);
   stop_price=NPrice(saved_stop);
   raw_stop_price=stop_price; // saved plans store only the final stop
   target_price=NPrice(saved_target);

   if(order_mode==0)
     {
      entry_price=NPrice(SymbolInfoDouble(_Symbol,is_buy ? SYMBOL_ASK : SYMBOL_BID));
      if((is_buy && !(stop_price<entry_price)) || (!is_buy && !(entry_price<stop_price)))
         return false;
      PutTargetAtRR();
     }
   else AutoPendingMode();

   ObjectSetDouble(0,LINE_E,OBJPROP_PRICE,entry_price);
   ObjectSetDouble(0,LINE_S,OBJPROP_PRICE,stop_price);
   ObjectSetDouble(0,LINE_T,OBJPROP_PRICE,target_price);
   ObjectSetString(0,EDIT_RR,OBJPROP_TEXT,DoubleToString(desired_rr,2));
   return true;
  }

void SetExpanded(const bool show)
  {
   expanded=show;
   // Collapse to a single tab with breathing room from the left chart edge.
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_XDISTANCE,expanded?10:8);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_XSIZE,expanded?320:40);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_YSIZE,expanded?370:22);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_BGCOLOR,expanded?UI_PANEL:UI_CAPTION);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_TIMEFRAMES,
                    expanded?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   ObjectSetInteger(0,PFX+"Title",OBJPROP_TIMEFRAMES,
                    expanded?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   ObjectSetInteger(0,PFX+"MinimizeHit",OBJPROP_XDISTANCE,expanded?300:10);
   ObjectSetInteger(0,PFX+"MinimizeHit",OBJPROP_XSIZE,expanded?24:36);
   ObjectSetInteger(0,PFX+"MinimizeHit",OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetInteger(0,PFX+"MinimizeLabel",OBJPROP_XDISTANCE,expanded?303:15);
   ObjectSetInteger(0,PFX+"MinimizeLabel",OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   SetText("MinimizeLabel",expanded?"[-]":"R +");
   string ids[]={"GroupAcct","GroupAcct_T","Symbol","Exposure","TradesToday","MaxTrCap",
                 "GroupOrder","GroupOrder_T","Order","PickSL","PickEntry","EntryLevel","Reset",
                 "GroupRisk","GroupRisk_T","RiskMode","RRCaption","CalcRisk",
                 "Metrics","Side","Execute","Status","TakeProfit"};
   for(int i=0;i<ArraySize(ids);i++)
      ObjectSetInteger(0,PFX+ids[i],OBJPROP_TIMEFRAMES,expanded?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   ObjectSetInteger(0,EDIT_RISK,OBJPROP_TIMEFRAMES,expanded?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   ObjectSetInteger(0,EDIT_RR,OBJPROP_TIMEFRAMES,expanded?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   ObjectSetInteger(0,EDIT_MAXTR,OBJPROP_TIMEFRAMES,expanded?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   // OBJ_EDIT does not reliably obey the show/hide timeframe flag, so also move
   // the edit boxes off-canvas when collapsed to guarantee they disappear.
   ObjectSetInteger(0,EDIT_RISK,OBJPROP_XDISTANCE,expanded?182:-1000);
   ObjectSetInteger(0,EDIT_MAXTR,OBJPROP_XDISTANCE,expanded?268:-1000);
   bool show_rr=expanded && use_take_profit;
   ObjectSetInteger(0,EDIT_RR,OBJPROP_XDISTANCE,show_rr?214:-1000);
   ObjectSetInteger(0,PFX+"RRCaption",OBJPROP_TIMEFRAMES,show_rr?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   ObjectSetInteger(0,PFX+"CalcRisk",OBJPROP_YDISTANCE,use_take_profit?230:207);
   string plan_objects[]={LINE_E,LINE_S,LABEL_E,LABEL_S};
   for(int i=0;i<ArraySize(plan_objects);i++)
      ObjectSetInteger(0,plan_objects[i],OBJPROP_TIMEFRAMES,
                       expanded?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   // Hidden plan lines must not remain draggable. Restore the normal entry
   // rule on expand: market entry is locked, pending entry is interactive.
   ObjectSetInteger(0,LINE_E,OBJPROP_SELECTABLE,expanded && order_mode!=0);
   ObjectSetInteger(0,LINE_S,OBJPROP_SELECTABLE,expanded);
   ObjectSetInteger(0,LINE_T,OBJPROP_TIMEFRAMES,
                    expanded && use_take_profit ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
   ObjectSetInteger(0,LABEL_T,OBJPROP_TIMEFRAMES,
                    expanded && use_take_profit ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
   ObjectSetInteger(0,LINE_T,OBJPROP_SELECTABLE,expanded && use_take_profit);
   PositionDock(true);
   SavePanelState();
  }

// Two-step controls: a coloured Side selector (blue BUY / red SELL) and a
// separate ARM ORDER button. Click Side to choose direction, ARM to arm, then
// click again to place. The armed button turns orange so the confirm step is
// unmistakable.
void RenderTradeButtons()
  {
   SetText("Side",is_buy?"BUY":"SELL");
   ObjectSetInteger(0,PFX+"Side",OBJPROP_BGCOLOR,is_buy?UI_BUY:UI_SELL);
   ObjectSetInteger(0,PFX+"Side",OBJPROP_COLOR,clrWhite);
   SetText("Execute",armed?"CLICK AGAIN TO ENTER":"ENTER TRADE");
   ObjectSetInteger(0,PFX+"Execute",OBJPROP_BGCOLOR,armed?UI_ARMED:UI_FACE);
   ObjectSetInteger(0,PFX+"Execute",OBJPROP_COLOR,armed?clrWhite:UI_TEXT);
   SetText("TakeProfit",use_take_profit
           ? StringFormat("TP  1:%.2f",desired_rr)
           : "NO TP");
   ObjectSetInteger(0,PFX+"TakeProfit",OBJPROP_BGCOLOR,
                    use_take_profit?UI_FACE:UI_ENTRY);
   ObjectSetInteger(0,PFX+"TakeProfit",OBJPROP_COLOR,
                    use_take_profit?UI_TEXT:clrWhite);
  }

void Disarm(const string status="Ready")
  {
   armed=false;
   RenderTradeButtons();
   SetText("Status",status);
  }

void RefreshPanel()
  {
   // Chart indicators (e.g. the pin/doji markers) delete and recreate their
   // objects on every new bar, which would otherwise stack them above us. When a
   // new bar appears, rebuild our objects last so the panel stays the opaque top
   // layer. This runs only at bar boundaries, so it never disturbs typing.
   datetime cur_bar=iTime(_Symbol,_Period,0);
   PositionDock();
   if(cur_bar!=panel_bar)
     {
      panel_bar=cur_bar;
      BuildChartObjects();
     }

   // Market orders execute at the live Ask (buy) or Bid (sell). Keep the
   // displayed entry line honest while still letting Stop/Target be dragged.
   if(order_mode==0)
     {
      entry_price=NPrice(SymbolInfoDouble(_Symbol,is_buy ? SYMBOL_ASK : SYMBOL_BID));
      ObjectSetDouble(0,LINE_E,OBJPROP_PRICE,entry_price);
      ObjectSetInteger(0,LINE_E,OBJPROP_SELECTABLE,false);
     }
   else ObjectSetInteger(0,LINE_E,OBJPROP_SELECTABLE,true);

   // Lot size uses the raw 1R distance (entry to wick). The displayed loss uses
   // the REAL padded stop, so if the spread buffer makes the true risk larger
   // than the planned amount, the panel shows that larger number honestly.
   double lots=CalculateLots(entry_price,raw_stop_price);
   double estimated_loss=lots*LossForOneLot(entry_price,stop_price);
   string currency=AccountInfoString(ACCOUNT_CURRENCY);
   string why="";
   bool valid=GeometryIsValid(why);

   long spread=SymbolInfoInteger(_Symbol,SYMBOL_SPREAD);
   // Keep the market row native and quiet. Only a genuinely high spread turns
   // red; normal and warning ranges remain standard dark text.
   color spread_color=(spread>=InpSpreadHigh ? UI_STOP : UI_TEXT);
   SetText("Symbol",StringFormat("%s  %s  |  %s  |  %d pt",_Symbol,
           RiskManagementAgent::TimeframeName((ENUM_TIMEFRAMES)_Period),
           RiskManagementAgent::Duration(RiskManagementAgent::CandleSecondsLeft(_Symbol,(ENUM_TIMEFRAMES)_Period)),
           (int)spread));
   ObjectSetInteger(0,PFX+"Symbol",OBJPROP_COLOR,spread_color);
   SetText("Order",ModeText());
   SetText("RiskMode",use_percent?"RISK %":"RISK MONEY");
   SetText("CalcRisk",StringFormat("Budget  %.2f %s",RiskMoney(),currency));
   string target_metric=use_take_profit
      ? StringFormat("TP 1:%.2f",CurrentRR()) : "NO TP";
   SetText("Metrics",StringFormat("%.*f lot  |  SL %.2f %s  |  %s",
           VolumeDigits(SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP)),lots,
           estimated_loss,currency,target_metric));

   int no_sl=0;
   double open_risk=OpenPositionRisk(no_sl);
   double base=AccountInfoDouble(InpUseBalance ? ACCOUNT_BALANCE : ACCOUNT_EQUITY);
   double open_percent=(base>0.0 ? open_risk/base*100.0 : 0.0);
   string missing=(no_sl>0 ? StringFormat("  |  %d no SL",no_sl) : "");
   SetText("Exposure",StringFormat("Open risk  %.2f %s (%.2f%%)%s",
           open_risk,currency,open_percent,missing));
   SetText("TradesToday",max_trades_per_day>0
           ? StringFormat("Trades today  %d / %d",trades_today,max_trades_per_day)
           : StringFormat("Trades today  %d",trades_today));

   color status_color=UI_MUTED;
   if(picking_entry)     { SetText("Status",entry_full ? "Click a candle: entry at its near edge" : "Click a candle: entry at its 50%"); status_color=UI_TEXT; }
   else if(picking_sl)   { SetText("Status",is_buy ? "BUY: arrow below candle" : "SELL: arrow above candle"); status_color=UI_TEXT; }
   else if(!valid)       { SetText("Status",why);                        status_color=UI_STOP; }
   else if(TradeLimitReached()) { SetText("Status",StringFormat("Daily limit reached (%d/%d)",trades_today,max_trades_per_day)); status_color=UI_STOP; }
   else if(lots<=0.0)    { SetText("Status","Below minimum lot");        status_color=UI_STOP; }
   else if(armed)        status_color=UI_STOP; // armed state is urgent, never decorative
   else                  SetText("Status","Ready");
   ObjectSetInteger(0,PFX+"Status",OBJPROP_COLOR,status_color);
   RenderTradeButtons();
   RefreshIndicatorButtons();
   ObjectSetInteger(0,LINE_T,OBJPROP_TIMEFRAMES,
                    expanded && use_take_profit ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
   ObjectSetInteger(0,LABEL_T,OBJPROP_TIMEFRAMES,
                    expanded && use_take_profit ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
   ObjectSetInteger(0,LINE_T,OBJPROP_SELECTABLE,expanded && use_take_profit);
   // The candle entry picker is for pending orders (Limit and Stop). Market entry
   // follows the live Ask/Bid, so hide it there. The FULL/50% toggle is Limit-only
   // because a Stop always enters at the candle's breakout edge; when it is hidden,
   // PICK ENTRY widens to fill the row.
   bool show_entry_pick=expanded && order_mode!=0;
   bool show_level=expanded && order_mode==1;
   ObjectSetInteger(0,PFX+"PickEntry",OBJPROP_TIMEFRAMES,show_entry_pick?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   ObjectSetInteger(0,PFX+"PickEntry",OBJPROP_XSIZE,show_level?90:134);
   ObjectSetInteger(0,PFX+"EntryLevel",OBJPROP_TIMEFRAMES,show_level?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   SetText("PickEntry",picking_entry?"CANCEL":"PICK ENTRY");
   SetText("EntryLevel",entry_full?"FULL":"50%");
   UpdateLineLabels();
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Execution: the ONLY function that can send an order              |
//+------------------------------------------------------------------+
void ExecuteOrder()
  {
   string why="";
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
      !MQLInfoInteger(MQL_TRADE_ALLOWED))
     {
      MessageBox("Enable Algo Trading to place orders","TRADE FAILED",MB_OK|MB_ICONERROR);
      Disarm();
      return;
     }
   if(!GeometryIsValid(why))
     {
      MessageBox(why,"TRADE FAILED",MB_OK|MB_ICONERROR);
      Disarm();
      return;
     }
   RecountTradesToday(); // exact account-wide count at the moment of sending
   if(TradeLimitReached())
     {
      MessageBox(StringFormat("Daily trade limit reached (%d/%d new trades).\n\nThe counter resets at the start of the next trading day. You can still manage or close open trades.",trades_today,max_trades_per_day),"TRADE BLOCKED",MB_OK|MB_ICONWARNING);
      Disarm(StringFormat("Daily limit %d/%d - blocked",trades_today,max_trades_per_day));
      return;
     }

   double actual_entry=(order_mode==0)
      ? SymbolInfoDouble(_Symbol,is_buy?SYMBOL_ASK:SYMBOL_BID)
      : entry_price;
   // Size on the raw 1R distance to match the panel; the broker SL is still the
   // padded stop_price sent below.
   double lots=CalculateLots(actual_entry,raw_stop_price);
   if(lots<=0.0)
     {
      MessageBox("No safe broker-valid lot size","TRADE FAILED",MB_OK|MB_ICONERROR);
      Disarm();
      return;
     }

   bool sent=false;
   string note="SimpleRiskPanel";
   double order_target=use_take_profit ? target_price : 0.0;
   if(order_mode==0)
      sent=is_buy ? trade.Buy(lots,_Symbol,0.0,stop_price,order_target,note)
                  : trade.Sell(lots,_Symbol,0.0,stop_price,order_target,note);
   else if(order_mode==1)
      sent=is_buy ? trade.BuyLimit(lots,entry_price,_Symbol,stop_price,order_target,ORDER_TIME_GTC,0,note)
                  : trade.SellLimit(lots,entry_price,_Symbol,stop_price,order_target,ORDER_TIME_GTC,0,note);
   else
      sent=is_buy ? trade.BuyStop(lots,entry_price,_Symbol,stop_price,order_target,ORDER_TIME_GTC,0,note)
                  : trade.SellStop(lots,entry_price,_Symbol,stop_price,order_target,ORDER_TIME_GTC,0,note);

   uint retcode=trade.ResultRetcode();
   bool accepted=sent &&
      (retcode==TRADE_RETCODE_DONE || retcode==TRADE_RETCODE_DONE_PARTIAL ||
       retcode==TRADE_RETCODE_PLACED);
   string result=StringFormat("retcode %u: %s",retcode,
                              trade.ResultRetcodeDescription());

   if(accepted)
     {
      // A new trade exists now (a deal, or a resting pending). Re-read the shared
      // account-wide count from history so the cap reflects it immediately.
      RecountTradesToday();
      string success_text;
      if(order_mode==0)
         success_text=StringFormat("TRADE ENTERED | %s %.*f @ %.*f",
              is_buy?"BUY":"SELL",
              VolumeDigits(SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP)),lots,
              (int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS),trade.ResultPrice());
      else
         success_text=StringFormat("PENDING ORDER PLACED | %s %s %.*f",
              is_buy?"BUY":"SELL",ModeText(),
              VolumeDigits(SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP)),lots);
      // Use MT5's native successful-operation sound.  Omitting the Windows
      // information icon prevents its generic information chime playing too.
      PlaySound("ok.wav");
      MessageBox(success_text,order_mode==0?"TRADE ENTERED":"ORDER PLACED",MB_OK);
      Disarm();
     }
   else
     {
      MessageBox(result,"TRADE FAILED",MB_OK|MB_ICONERROR);
      Disarm();
     }

   PrintFormat("SimpleRiskPanel %s | sent=%s | order=%I64u | deal=%I64u | %s",
               accepted?"accepted":"rejected",sent?"true":"false",
               trade.ResultOrder(),trade.ResultDeal(),result);
  }

//+------------------------------------------------------------------+
//| Panel construction                                               |
//+------------------------------------------------------------------+
// Create every foreground control of the panel. MT5 draws foreground objects in
// creation order and gives no draw-order API, so whatever is created last sits
// on top. This is called at init and again whenever chart indicators (e.g. the
// pin/doji markers) redraw on a new bar, so the panel always wins the top layer.
void CreatePanelControls()
  {
   // Match MT5's native toolbox/dialog styling and keep the panel above chart
   // drawings. Z-order affects mouse priority; BACK=false keeps it foreground.
   ObjectCreate(0,PFX+"Panel",OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_XDISTANCE,10);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_YDISTANCE,25);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_XSIZE,320);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_YSIZE,370);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_BGCOLOR,UI_PANEL);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_BORDER_COLOR,UI_BORDER);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_BACK,false);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_ZORDER,UI_Z_PANEL);

   // Title bar: a classic blue caption band with white title and a collapse box.
   // SetExpanded reduces it to a small edge tab when collapsed.
   ObjectCreate(0,PFX+"Caption",OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_XDISTANCE,10);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_YDISTANCE,25);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_XSIZE,320);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_YSIZE,22);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_BGCOLOR,UI_CAPTION);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_COLOR,UI_CAPTION);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_BACK,false);
   ObjectSetInteger(0,PFX+"Caption",OBJPROP_ZORDER,UI_Z_GROUP);
   MakeLabel("Title","RISK MANAGER",20,30,clrWhite,9);

   // Account exposure and market context first, so existing risk is seen before
   // planning more. One titled group, full width.
   // Account exposure, market context, and the daily trade cap sit together at
   // the top: see existing risk and today's trade budget before planning more.
   MakeGroup("GroupAcct","MARKET / ACCOUNT",16,52,308,74);
   MakeLabel("Symbol","",24,70,UI_TEXT,9);
   MakeLabel("Exposure","",24,88,UI_TEXT,9);
   // Keep the day's count separate from open risk; 0 disables the editable cap.
   MakeLabel("TradesToday","",24,108,UI_TEXT,8);
   MakeLabel("MaxTrCap","Limit",228,108,UI_MUTED,8);
   MakeEdit(EDIT_MAXTR,IntegerToString(max_trades_per_day),268,104,48,18);

   // Left group: order type and the candle entry/stop pickers.
   MakeGroup("GroupOrder","TRADE",16,132,150,146);
   MakeButton("Side","BUY",24,150,134,24);
   MakeButton("Order","MARKET",24,180,134,24);
   MakeButton("PickSL","PICK SL",24,210,134,24);
   // Pending-only: pick the entry from a candle. FULL = candle edge nearest
   // price, 50% = candle midpoint. Hidden in Market mode (entry = Ask/Bid).
   MakeButton("PickEntry","PICK ENTRY",24,240,90,24);
   MakeButton("EntryLevel",entry_full?"FULL":"50%",118,240,40,24);
   ObjectSetInteger(0,PFX+"PickEntry",OBJPROP_FONTSIZE,8);
   ObjectSetInteger(0,PFX+"EntryLevel",OBJPROP_FONTSIZE,8);
   ObjectSetString(0,PFX+"PickEntry",OBJPROP_TOOLTIP,"Click a candle to set the pending entry");
   ObjectSetString(0,PFX+"EntryLevel",OBJPROP_TOOLTIP,"Entry level: FULL candle edge or 50% midpoint");

   // Right group: risk sizing inputs and the calculated money risk.
   MakeGroup("GroupRisk","RISK / REWARD",174,132,150,146);
   MakeButton("RiskMode","RISK %",182,150,134,22);
   MakeEdit(EDIT_RISK,DoubleToString(risk_value,2),182,176,134,22);
   MakeLabel("RRCaption","R:R",182,206,UI_TEXT,8);
   MakeEdit(EDIT_RR,DoubleToString(desired_rr,2),214,202,102,22);
   MakeLabel("CalcRisk","",182,230,UI_MUTED,8);

   // Result line, then the primary Buy/Sell actions and status.
   MakeLabel("Metrics","",24,286,UI_TEXT,9);
   MakeButton("TakeProfit","TP BY R:R",16,308,150,25);
   MakeButton("Reset","RESET",174,308,150,25);
   MakeLabel("Status","Ready",24,373,UI_MUTED,8);
   MakeButton("Execute","ENTER TRADE",16,338,308,30);
   RenderTradeButtons();
  }

// The dock stays on the left. It moves below the full Risk Manager or below
// its small tab, so any combination of expanded/collapsed states stays separate.
void PositionDock(const bool force=false)
  {
   int width=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS,0);
   if(!force && width==dock_chart_width) return;
   dock_chart_width=width;
   int left=dock_expanded ? 10 : 8;
   int top=expanded ? 405 : 55;
   string ids[]={"DockPanel","DockTitle","DockCollapse",
                 "CandleToggle","SessionToggle","HistoryToggle","NewsToggle"};
   int xs[]={0,10,dock_expanded?292:2,6,82,158,234};
   int ys[]={0,5,2,28,28,28,28};
   for(int i=0;i<ArraySize(ids);i++)
     {
      ObjectSetInteger(0,PFX+ids[i],OBJPROP_XDISTANCE,left+xs[i]);
      ObjectSetInteger(0,PFX+ids[i],OBJPROP_YDISTANCE,top+ys[i]);
     }
   string marks[]={"CandleMark","SessionMark","HistoryMark","NewsMark"};
   int mark_xs[]={12,88,164,240};
   for(int i=0;i<ArraySize(marks);i++)
     {
      ObjectSetInteger(0,PFX+marks[i],OBJPROP_XDISTANCE,left+mark_xs[i]);
      ObjectSetInteger(0,PFX+marks[i],OBJPROP_YDISTANCE,top+35);
     }
  }

void SetDockExpanded(const bool show)
  {
   dock_expanded=show;
   ObjectSetInteger(0,PFX+"DockPanel",OBJPROP_XSIZE,show?320:40);
   ObjectSetInteger(0,PFX+"DockPanel",OBJPROP_YSIZE,show?58:22);
   ObjectSetInteger(0,PFX+"DockPanel",OBJPROP_BGCOLOR,show?UI_PANEL:UI_DOCK);
   ObjectSetInteger(0,PFX+"DockTitle",OBJPROP_TIMEFRAMES,
                    show?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   ObjectSetInteger(0,PFX+"DockCollapse",OBJPROP_XSIZE,show?20:36);
   ObjectSetInteger(0,PFX+"DockCollapse",OBJPROP_BGCOLOR,UI_DOCK);
   ObjectSetInteger(0,PFX+"DockCollapse",OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(0,PFX+"DockCollapse",OBJPROP_BORDER_COLOR,UI_DOCK);
   SetText("DockCollapse",show?"-":"T +");
   string ids[]={"CandleToggle","SessionToggle","HistoryToggle","NewsToggle"};
   for(int i=0;i<ArraySize(ids);i++)
      ObjectSetInteger(0,PFX+ids[i],OBJPROP_TIMEFRAMES,
                       show?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   string marks[]={"CandleMark","SessionMark","HistoryMark","NewsMark"};
   for(int i=0;i<ArraySize(marks);i++)
      ObjectSetInteger(0,PFX+marks[i],OBJPROP_TIMEFRAMES,
                       show?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   PositionDock(true);
   SavePanelState();
  }

void CreateDockControls()
  {
   string name=PFX+"DockPanel";
   ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,320);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,58);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,UI_PANEL);
   ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,UI_BORDER);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,UI_Z_PANEL);
   MakeLabel("DockTitle","CHART TOOLS",20,380,UI_DOCK,8);
   MakeButton("DockCollapse","-",302,377,20,18);
   ObjectSetString(0,PFX+"DockCollapse",OBJPROP_TOOLTIP,"Expand or collapse Chart Tools");
   MakeButton("CandleToggle","CANDLES",16,403,72,22);
   MakeButton("SessionToggle","SESSIONS",92,403,72,22);
   MakeButton("HistoryToggle","HISTORY",168,403,72,22);
   MakeButton("NewsToggle","NEWS",244,403,72,22);
   MakeStatusMark("CandleMark");
   MakeStatusMark("SessionMark");
   MakeStatusMark("HistoryMark");
   MakeStatusMark("NewsMark");
   string ids[]={"CandleToggle","SessionToggle","HistoryToggle","NewsToggle"};
   for(int i=0;i<ArraySize(ids);i++)
      ObjectSetInteger(0,PFX+ids[i],OBJPROP_FONTSIZE,8);
   SetDockExpanded(dock_expanded);
  }

// Create the three draggable plan lines and their labels at the current plan
// prices (or sensible defaults before a plan exists). These stay BACK=true so
// they sit behind the opaque panel while remaining selectable on the open chart.
void CreatePlanLines()
  {
   double mid=MidPrice();
   MakeLine(LINE_E,entry_price >0.0 ? entry_price : mid,       UI_ENTRYLN,STYLE_DOT);
   ObjectSetInteger(0,LINE_E,OBJPROP_WIDTH,1);
   MakeLine(LINE_S,stop_price  >0.0 ? stop_price  : mid*0.995, UI_STOP,  STYLE_DASH);
   MakeLine(LINE_T,target_price>0.0 ? target_price: mid*1.010, UI_TARGET,STYLE_DASH);
   MakeLineLabel(LABEL_E,UI_ENTRYLN);
   MakeLineLabel(LABEL_S,UI_STOP);
   MakeLineLabel(LABEL_T,UI_TARGET);
  }

// Rebuild the whole feature from scratch, newest-on-top. Deleting first and
// recreating is what forces the panel back above indicator markers that redrew
// after us. Globals hold the live prices, so recreated lines keep their levels.
void BuildChartObjects()
  {
   ObjectsDeleteAll(0,PFX);
   CreatePlanLines();
   // MT5 foreground objects stack by creation order. Create the opaque panel
   // last so its background and controls cover every plan/indicator drawing.
   CreatePanelControls();
   CreateDockControls();
   SetExpanded(expanded);
   // A native hit area plus a visible label keep the collapse control readable
   // even when MT5's small button glyph is not painted over the caption.
   MakeButton("MinimizeHit","",expanded?300:10,27,expanded?24:36,18);
   ObjectSetInteger(0,PFX+"MinimizeHit",OBJPROP_BGCOLOR,UI_CAPTION);
   ObjectSetInteger(0,PFX+"MinimizeHit",OBJPROP_BORDER_COLOR,UI_CAPTION);
   ObjectSetInteger(0,PFX+"MinimizeHit",OBJPROP_ZORDER,UI_Z_ITEM+10);
   MakeLabel("MinimizeLabel",expanded?"[-]":"R +",expanded?303:15,29,
             clrWhite,9);
   ObjectSetInteger(0,PFX+"MinimizeLabel",OBJPROP_ZORDER,UI_Z_ITEM+11);
   ObjectSetString(0,PFX+"MinimizeHit",OBJPROP_TOOLTIP,
                   "Expand or collapse Risk Manager");
   ObjectSetString(0,PFX+"MinimizeLabel",OBJPROP_TOOLTIP,
                   "Expand or collapse Risk Manager");
   UpdateLineLabels();
  }

//+------------------------------------------------------------------+
//| Standard Expert Advisor events                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(InpDeviation);
   trade.SetTypeFillingBySymbol(_Symbol);
   spread_comp=InpSpreadComp;
   // Restore preferences saved for this chart window. Changing symbol or
   // timeframe reinitializes an EA, but ChartID remains the same.
   risk_value=RiskManagementAgent::LoadNumber("risk",InpRiskPercent);
   desired_rr=MathMax(0.1,RiskManagementAgent::LoadNumber("rr",InpStartRR));
   use_percent=(RiskManagementAgent::LoadNumber("percent",1.0)>0.5);
   is_buy=(RiskManagementAgent::LoadNumber("buy",1.0)>0.5);
   order_mode=(int)RiskManagementAgent::LoadNumber("order",0.0);
   expanded=(RiskManagementAgent::LoadNumber("expanded",1.0)>0.5);
   dock_expanded=(RiskManagementAgent::LoadNumber("dockexpanded",1.0)>0.5);
   use_take_profit=(RiskManagementAgent::LoadNumber("takeprofit",1.0)>0.5);
   entry_full=(RiskManagementAgent::LoadNumber("entryfull",1.0)>0.5);
   max_trades_per_day=(int)RiskManagementAgent::LoadNumber("maxtrades",(double)InpMaxTradesPerDay);
   if(max_trades_per_day<0) max_trades_per_day=0;
   RecountTradesToday();

   // CHART_FOREGROUND draws candles over graphical objects. Disable it while
   // this EA is attached so the panel is an absolute opaque top layer, then
   // restore the user's original preference in OnDeinit().
   saved_chart_foreground=(bool)ChartGetInteger(0,CHART_FOREGROUND);
   ChartSetInteger(0,CHART_FOREGROUND,false);
   bool show_history=(RiskManagementAgent::LoadNumber("historyvisible",0.0)>0.5);
   ChartSetInteger(0,CHART_SHOW_TRADE_HISTORY,show_history);

   BuildChartObjects();
   ChartSetInteger(0,CHART_EVENT_MOUSE_MOVE,true);
   if(!RestorePlanState()) ResetLines();
   SetExpanded(expanded);
   panel_bar=iTime(_Symbol,_Period,0);
   RefreshPanel();
   EventSetTimer(1); // update account, spread, and market entry once per second
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   SavePanelState();
   SavePlanState();
   EventKillTimer();
   if(candle_handle!=INVALID_HANDLE) IndicatorRelease(candle_handle);
   if(session_handle!=INVALID_HANDLE) IndicatorRelease(session_handle);
   if(news_handle!=INVALID_HANDLE) IndicatorRelease(news_handle);
   ObjectsDeleteAll(0,PFX); // only our SRP_ objects
   ChartSetInteger(0,CHART_FOREGROUND,saved_chart_foreground);
   ChartRedraw();
  }

void OnTick() { RefreshPanel(); }
// History read stays on the 1-second timer, out of the per-tick path, so the
// shared daily count refreshes when another chart/instrument opens a trade.
void OnTimer(){ RecountTradesToday(); RefreshPanel(); }

void OnChartEvent(const int id,const long &lparam,const double &dparam,
                  const string &sparam)
  {
   if(id==CHARTEVENT_MOUSE_MOVE && (picking_sl || picking_entry))
     {
      int subwindow=0;
      datetime cursor_time=0;
      double cursor_price=0.0;
      if(ChartXYToTimePrice(0,(int)lparam,(int)dparam,subwindow,cursor_time,cursor_price) && subwindow==0)
        {
         int shift=iBarShift(_Symbol,_Period,cursor_time,false);
         if(shift>=0 && shift!=hover_shift)
           {
            hover_shift=shift;
            HighlightCandle(shift);
            ChartRedraw();
           }
        }
      return;
     }

   // A chart click confirms the candle currently outlined by PICK SL / PICK ENTRY.
   if(id==CHARTEVENT_CLICK && (picking_sl || picking_entry) && hover_shift>=0)
     {
      if(picking_entry) ApplyCandleEntry(hover_shift);
      else              ApplyCandleStop(hover_shift);
      RefreshPanel();
      return;
     }

   // Read prices after any of our three lines is dragged.
   if(id==CHARTEVENT_OBJECT_DRAG &&
      (sparam==LINE_E || sparam==LINE_S || sparam==LINE_T))
     {
      entry_price=ObjectGetDouble(0,LINE_E,OBJPROP_PRICE);
      stop_price=ObjectGetDouble(0,LINE_S,OBJPROP_PRICE);
      target_price=ObjectGetDouble(0,LINE_T,OBJPROP_PRICE);
      // A hand-dragged stop is placed exactly where the user wants it, so there
      // is no spread buffer to strip: 1R is the full dragged distance.
      if(sparam==LINE_S) raw_stop_price=stop_price;
      if(use_take_profit) desired_rr=CurrentRR();
      ObjectSetString(0,EDIT_RR,OBJPROP_TEXT,DoubleToString(desired_rr,2));
      AutoPendingMode(); // Limit vs Stop follows where the entry line now sits
      SavePlanState();
      CancelCandlePick();
      CancelEntryPick();
      Disarm("Lines changed - review and arm again");
      RefreshPanel();
      return;
     }

   // Typed risk: accept only a positive number.
   if(id==CHARTEVENT_OBJECT_ENDEDIT && sparam==EDIT_RISK)
     {
      double v=StringToDouble(ObjectGetString(0,EDIT_RISK,OBJPROP_TEXT));
      if(v>0.0) risk_value=v;
      ObjectSetString(0,EDIT_RISK,OBJPROP_TEXT,DoubleToString(risk_value,2));
      Disarm("Risk changed - review and arm again");
     }

   // Typed R:R moves the target line while preserving entry and stop.
   if(id==CHARTEVENT_OBJECT_ENDEDIT && sparam==EDIT_RR && use_take_profit)
     {
      double v=StringToDouble(ObjectGetString(0,EDIT_RR,OBJPROP_TEXT));
      if(v>0.0) desired_rr=v;
      ObjectSetString(0,EDIT_RR,OBJPROP_TEXT,DoubleToString(desired_rr,2));
      PutTargetAtRR();
      SavePlanState();
      Disarm("R:R changed - target moved");
     }

   // Typed daily trade cap: a non-negative whole number. 0 disables the guard.
   if(id==CHARTEVENT_OBJECT_ENDEDIT && sparam==EDIT_MAXTR)
     {
      int v=(int)StringToInteger(ObjectGetString(0,EDIT_MAXTR,OBJPROP_TEXT));
      if(v<0) v=0;
      max_trades_per_day=v;
      ObjectSetString(0,EDIT_MAXTR,OBJPROP_TEXT,IntegerToString(max_trades_per_day));
      SavePanelState();
      Disarm(max_trades_per_day>0
             ? StringFormat("Daily cap set to %d new trades",max_trades_per_day)
             : "Daily trade cap disabled");
     }

   if(id!=CHARTEVENT_OBJECT_CLICK) { RefreshPanel(); return; }

   if(sparam==PFX+"MinimizeHit" || sparam==PFX+"MinimizeLabel")
      SetExpanded(!expanded);
   else if(sparam==PFX+"Side")
     {
      is_buy=!is_buy;
      CancelCandlePick();
      CancelEntryPick();
      ResetLines();
      Disarm("Side reset");
     }
   else if(sparam==PFX+"Order")
     {
      order_mode=(order_mode+1)%3;
      CancelCandlePick();
      CancelEntryPick();
      ResetLines();
      Disarm(ModeText()+" reset");
     }
   else if(sparam==PFX+"RiskMode")
     {
      use_percent=!use_percent;
      risk_value=use_percent ? InpRiskPercent : InpRiskMoney;
      ObjectSetString(0,EDIT_RISK,OBJPROP_TEXT,DoubleToString(risk_value,2));
      Disarm("Risk mode changed");
     }
   else if(sparam==PFX+"TakeProfit")
     {
      use_take_profit=!use_take_profit;
      if(use_take_profit) PutTargetAtRR();
      SavePanelState();
      SavePlanState();
      Disarm(use_take_profit ? "Take Profit enabled - review target"
                             : "No TP - exit is uncapped/manual");
      SetExpanded(expanded);
     }
   else if(sparam==PFX+"Reset")
     {
      desired_rr=3.0; // Reset restores the default 3R target
      ObjectSetString(0,EDIT_RR,OBJPROP_TEXT,DoubleToString(desired_rr,2));
      CancelCandlePick();
      CancelEntryPick();
      ResetLines();
      Disarm("Reset to 3R");
     }
   else if(sparam==PFX+"CandleToggle")
     {
      ToggleIndicator(CANDLE_NAME,"Battlestation\\CandleMarkers",candle_handle);
      BuildChartObjects();
     }
   else if(sparam==PFX+"SessionToggle")
     {
      ToggleIndicator(SESSION_NAME,"Battlestation\\SessionMarkers",session_handle);
      BuildChartObjects();
     }
   else if(sparam==PFX+"HistoryToggle")
     {
      bool show=!((bool)ChartGetInteger(0,CHART_SHOW_TRADE_HISTORY));
      if(ChartSetInteger(0,CHART_SHOW_TRADE_HISTORY,show))
         RiskManagementAgent::SaveNumber("historyvisible",show?1.0:0.0);
     }
   else if(sparam==PFX+"NewsToggle")
     {
      ToggleIndicator(NEWS_NAME,"Battlestation\\NewsMarkers",news_handle);
      BuildChartObjects();
     }
   else if(sparam==PFX+"DockCollapse") SetDockExpanded(!dock_expanded);
   else if(sparam==PFX+"PickSL")
     {
      if(picking_sl) CancelCandlePick();
      else
        {
         CancelEntryPick(); // the two pickers are mutually exclusive
         picking_sl=true;
         hover_shift=-1;
         SetText("PickSL","CANCEL");
         Disarm(is_buy ? "BUY: arrow below candle" : "SELL: arrow above candle");
        }
     }
   else if(sparam==PFX+"PickEntry")
     {
      // Entry picking is for pending orders (Limit and Stop), not Market.
      if(order_mode==0)
         Disarm("PICK ENTRY needs LIMIT or STOP mode");
      else if(picking_entry) CancelEntryPick();
      else
        {
         CancelCandlePick(); // the two pickers are mutually exclusive
         picking_entry=true;
         hover_shift=-1;
         SetText("PickEntry","CANCEL");
         Disarm(EntryPickPrompt());
        }
     }
   else if(sparam==PFX+"EntryLevel")
     {
      entry_full=!entry_full;
      SetText("EntryLevel",entry_full?"FULL":"50%");
      SavePanelState();
      if(picking_entry && hover_shift>=0) HighlightCandle(hover_shift);
      Disarm(entry_full ? "Entry level: full candle edge"
                        : "Entry level: 50% of candle");
     }
   else if(sparam==PFX+"Execute")
     {
      if(!armed)
        {
         string why="";
         double lots=CalculateLots(entry_price,stop_price);
         RecountTradesToday(); // exact account-wide count before arming
         if(TradeLimitReached())
           {
            MessageBox(StringFormat("Daily trade limit reached (%d/%d new trades).\n\nThe counter resets at the start of the next trading day. You can still manage or close open trades.",trades_today,max_trades_per_day),"CANNOT ARM ORDER",MB_OK|MB_ICONWARNING);
            Disarm(StringFormat("Daily limit %d/%d - blocked",trades_today,max_trades_per_day));
           }
         else if(!GeometryIsValid(why))
           {
            MessageBox(why,"CANNOT ARM ORDER",MB_OK|MB_ICONERROR);
            Disarm(why);
           }
         else if(lots<=0.0)
           {
            string lot_error="The selected risk and stop distance produce a lot size below the broker minimum.\n\nIncrease risk or move the stop closer, then try again.";
            MessageBox(lot_error,"CANNOT ARM ORDER",MB_OK|MB_ICONERROR);
            Disarm("No safe broker-valid lot size");
           }
         else
           {
            armed=true;
            RenderTradeButtons();
            SetText("Status","ARMED - verify side, prices, risk, and lot");
           }
        }
      else ExecuteOrder();
     }

   // MT5 buttons stay visually pressed unless we release their state.
   if(StringFind(sparam,PFX)==0)
      ObjectSetInteger(0,sparam,OBJPROP_STATE,false);
   RefreshPanel();
  }
