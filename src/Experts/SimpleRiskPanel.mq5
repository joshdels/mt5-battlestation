//+------------------------------------------------------------------+
//| SimpleRiskPanel.mq5                                              |
//| A beginner-friendly MT5 risk panel and draggable R:R tool.       |
//|                                                                  |
//| IMPORTANT: "Risk" means the planned loss if Stop Loss is hit.   |
//| It is NOT margin, position value, or guaranteed maximum loss.    |
//| Slippage, gaps, commissions, and swaps can change the real loss. |
//+------------------------------------------------------------------+
#property copyright "MT5 Battlestation"
#property version   "1.20"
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
const string PICK_ARROW= "SRP_CandleArrow";

//--- MT5-native visual language: light workspace, raised controls, system text.
const color UI_FACE    = C'240,240,240';
const color UI_PANEL   = C'232,232,232';
const color UI_BORDER  = C'128,128,128';
const color UI_TEXT    = C'32,32,32';
const color UI_MUTED   = C'96,96,96';
const color UI_ENTRY   = C'70,70,70';
const color UI_STOP    = C'220,20,60';
const color UI_TARGET  = C'30,144,255';
const long  UI_Z_PANEL = 1000;
const long  UI_Z_ITEM  = 1010;

//--- Small state machine for the panel.
bool   use_percent = true;     // percent risk or fixed account-currency risk
bool   is_buy      = true;     // buy plan or sell plan
int    order_mode  = 0;        // 0=Market, 1=Limit, 2=Stop
bool   armed       = false;    // first click arms; second click sends
bool   expanded    = true;     // compact header or full panel
bool   picking_sl  = false;    // hover and click a candle to place the stop
int    hover_shift = -1;
double risk_value  = 1.0;
double desired_rr  = 2.0;
double entry_price = 0.0;
double stop_price  = 0.0;
double target_price= 0.0;

//+------------------------------------------------------------------+
//| Helpers: prices, colors, and object creation                     |
//+------------------------------------------------------------------+
double NPrice(const double p)
  {
   return NormalizeDouble(p,(int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS));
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

double CurrentRR()
  {
   double risk=MathAbs(entry_price-stop_price);
   if(risk<=0.0) return 0.0;
   return MathAbs(target_price-entry_price)/risk;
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
//| Line logic                                                       |
//+------------------------------------------------------------------+
void PutTargetAtRR()
  {
   double distance=MathAbs(entry_price-stop_price);
   target_price=NPrice(is_buy ? entry_price+distance*desired_rr
                              : entry_price-distance*desired_rr);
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
   double arrow_price=is_buy ? low-arrow_gap : high+arrow_gap;
   if(ObjectFind(0,PICK_ARROW)<0)
      ObjectCreate(0,PICK_ARROW,OBJ_ARROW,0,center,arrow_price);
   else ObjectMove(0,PICK_ARROW,0,center,arrow_price);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_ARROWCODE,is_buy ? 233 : 234);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_COLOR,clrBlack);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_WIDTH,2);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,PICK_ARROW,OBJPROP_BACK,true);
  }

void ApplyCandleStop(const int shift)
  {
   double buffer=(double)SymbolInfoInteger(_Symbol,SYMBOL_SPREAD)*_Point;
   stop_price=NPrice(is_buy ? iLow(_Symbol,_Period,shift)-buffer
                            : iHigh(_Symbol,_Period,shift)+buffer);
   ObjectSetDouble(0,LINE_S,OBJPROP_PRICE,stop_price);
   PutTargetAtRR();
   CancelCandlePick();
   SavePlanState();
   Disarm("SL set from candle + spread");
  }

bool GeometryIsValid(string &why)
  {
   if(entry_price<=0 || stop_price<=0 || target_price<=0)
     { why="Prices must be above zero"; return false; }
   if(is_buy && !(stop_price<entry_price && target_price>entry_price))
     { why="BUY needs Stop < Entry < Target"; return false; }
   if(!is_buy && !(target_price<entry_price && entry_price<stop_price))
     { why="SELL needs Target < Entry < Stop"; return false; }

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

void SavePanelState()
  {
   RiskManagementAgent::SaveNumber("risk",risk_value);
   RiskManagementAgent::SaveNumber("rr",desired_rr);
   RiskManagementAgent::SaveNumber("percent",use_percent?1.0:0.0);
   RiskManagementAgent::SaveNumber("buy",is_buy?1.0:0.0);
   RiskManagementAgent::SaveNumber("order",order_mode);
   RiskManagementAgent::SaveNumber("expanded",expanded?1.0:0.0);
  }

string PlanField(const string field)
  {
   return "plan."+_Symbol+"."+IntegerToString((int)_Period)+"."+field;
  }

void SavePlanState()
  {
   if(entry_price<=0.0 || stop_price<=0.0 || target_price<=0.0) return;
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
   if(saved_entry<=0.0 || saved_stop<=0.0 || saved_target<=0.0) return false;

   bool saved_buy=(RiskManagementAgent::LoadNumber(PlanField("buy"),is_buy?1.0:0.0)>0.5);
   int saved_order=(int)RiskManagementAgent::LoadNumber(PlanField("order"),(double)order_mode);
   if(saved_order<0 || saved_order>2) saved_order=0;
   if((saved_buy && !(saved_stop<saved_entry && saved_target>saved_entry)) ||
      (!saved_buy && !(saved_target<saved_entry && saved_entry<saved_stop)))
      return false;

   is_buy=saved_buy;
   order_mode=saved_order;
   desired_rr=MathMax(0.1,RiskManagementAgent::LoadNumber(PlanField("rr"),desired_rr));
   entry_price=NPrice(saved_entry);
   stop_price=NPrice(saved_stop);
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
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_YSIZE,expanded?332:40);
   SetText("Collapse",expanded?"-":"+");
   string ids[]={"Divider1","MarketSection","Symbol","Divider2","PlanSection",
                 "Side","Order","RiskMode","RRCaption","PickSL","Reset","Metrics",
                 "Divider3","AccountSection","Exposure","Divider4","Execute","Status"};
   for(int i=0;i<ArraySize(ids);i++)
      ObjectSetInteger(0,PFX+ids[i],OBJPROP_TIMEFRAMES,expanded?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   ObjectSetInteger(0,EDIT_RISK,OBJPROP_TIMEFRAMES,expanded?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   ObjectSetInteger(0,EDIT_RR,OBJPROP_TIMEFRAMES,expanded?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
   SavePanelState();
  }

void Disarm(const string status="Ready")
  {
   armed=false;
   SetText("Execute","ARM ORDER");
   ObjectSetInteger(0,PFX+"Execute",OBJPROP_BGCOLOR,UI_FACE);
   ObjectSetInteger(0,PFX+"Execute",OBJPROP_COLOR,UI_TEXT);
   SetText("Status",status);
  }

void RefreshPanel()
  {
   // Market orders execute at the live Ask (buy) or Bid (sell). Keep the
   // displayed entry line honest while still letting Stop/Target be dragged.
   if(order_mode==0)
     {
      entry_price=NPrice(SymbolInfoDouble(_Symbol,is_buy ? SYMBOL_ASK : SYMBOL_BID));
      ObjectSetDouble(0,LINE_E,OBJPROP_PRICE,entry_price);
      ObjectSetInteger(0,LINE_E,OBJPROP_SELECTABLE,false);
     }
   else ObjectSetInteger(0,LINE_E,OBJPROP_SELECTABLE,true);

   double lots=CalculateLots(entry_price,stop_price);
   double estimated_loss=lots*LossForOneLot(entry_price,stop_price);
   string currency=AccountInfoString(ACCOUNT_CURRENCY);
   string side=is_buy ? "BUY" : "SELL";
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
   SetText("Side",side);
   SetText("Order",ModeText());
   SetText("RiskMode",use_percent?"RISK %":"RISK MONEY");
   SetText("Metrics",StringFormat("Lot %.*f  |  %.2f %s  |  1:%.2f",
           VolumeDigits(SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP)),lots,
           estimated_loss,currency,CurrentRR()));

   int no_sl=0;
   double open_risk=OpenPositionRisk(no_sl);
   double base=AccountInfoDouble(InpUseBalance ? ACCOUNT_BALANCE : ACCOUNT_EQUITY);
   double open_percent=(base>0.0 ? open_risk/base*100.0 : 0.0);
   string missing=(no_sl>0 ? StringFormat("  |  %d no SL",no_sl) : "");
   SetText("Exposure",StringFormat("Open SL risk  %.2f %s  |  %.2f%%%s",
           open_risk,currency,open_percent,missing));

   color status_color=UI_MUTED;
   if(picking_sl)        { SetText("Status",is_buy ? "BUY: arrow below candle" : "SELL: arrow above candle"); status_color=UI_TEXT; }
   else if(!valid)       { SetText("Status",why);                        status_color=UI_STOP; }
   else if(lots<=0.0)    { SetText("Status","Below minimum lot");        status_color=UI_STOP; }
   else if(armed)        status_color=UI_STOP; // armed state is urgent, never decorative
   else                  SetText("Status","Ready");
   ObjectSetInteger(0,PFX+"Status",OBJPROP_COLOR,status_color);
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

   double actual_entry=(order_mode==0)
      ? SymbolInfoDouble(_Symbol,is_buy?SYMBOL_ASK:SYMBOL_BID)
      : entry_price;
   double lots=CalculateLots(actual_entry,stop_price);
   if(lots<=0.0)
     {
      MessageBox("No safe broker-valid lot size","TRADE FAILED",MB_OK|MB_ICONERROR);
      Disarm();
      return;
     }

   bool sent=false;
   string note="SimpleRiskPanel";
   if(order_mode==0)
      sent=is_buy ? trade.Buy(lots,_Symbol,0.0,stop_price,target_price,note)
                  : trade.Sell(lots,_Symbol,0.0,stop_price,target_price,note);
   else if(order_mode==1)
      sent=is_buy ? trade.BuyLimit(lots,entry_price,_Symbol,stop_price,target_price,ORDER_TIME_GTC,0,note)
                  : trade.SellLimit(lots,entry_price,_Symbol,stop_price,target_price,ORDER_TIME_GTC,0,note);
   else
      sent=is_buy ? trade.BuyStop(lots,entry_price,_Symbol,stop_price,target_price,ORDER_TIME_GTC,0,note)
                  : trade.SellStop(lots,entry_price,_Symbol,stop_price,target_price,ORDER_TIME_GTC,0,note);

   uint retcode=trade.ResultRetcode();
   bool accepted=sent &&
      (retcode==TRADE_RETCODE_DONE || retcode==TRADE_RETCODE_DONE_PARTIAL ||
       retcode==TRADE_RETCODE_PLACED);
   string result=StringFormat("retcode %u: %s",retcode,
                              trade.ResultRetcodeDescription());

   if(accepted)
     {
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
      MessageBox(success_text,order_mode==0?"TRADE ENTERED":"ORDER PLACED",
                 MB_OK|MB_ICONINFORMATION);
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
//| Standard Expert Advisor events                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(InpDeviation);
   trade.SetTypeFillingBySymbol(_Symbol);
   // Restore preferences saved for this chart window. Changing symbol or
   // timeframe reinitializes an EA, but ChartID remains the same.
   risk_value=RiskManagementAgent::LoadNumber("risk",InpRiskPercent);
   desired_rr=MathMax(0.1,RiskManagementAgent::LoadNumber("rr",InpStartRR));
   use_percent=(RiskManagementAgent::LoadNumber("percent",1.0)>0.5);
   is_buy=(RiskManagementAgent::LoadNumber("buy",1.0)>0.5);
   order_mode=(int)RiskManagementAgent::LoadNumber("order",0.0);
   expanded=(RiskManagementAgent::LoadNumber("expanded",1.0)>0.5);

   // Match MT5's native toolbox/dialog styling and keep the panel above chart
   // drawings. Z-order affects mouse priority; BACK=false keeps it foreground.
   ObjectCreate(0,PFX+"Panel",OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_XDISTANCE,10);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_YDISTANCE,25);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_XSIZE,300);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_YSIZE,332);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_BGCOLOR,UI_PANEL);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_BORDER_COLOR,UI_BORDER);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_BACK,false);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_ZORDER,UI_Z_PANEL);

   // Header band
   MakeLabel("Title","Risk Manager",22,34,UI_TEXT,10);
   MakeButton("Collapse","-",272,30,26,20);
   MakeDivider("Divider1",56);

   // Account exposure first: the trader sees existing risk before planning more.
   MakeLabel("AccountSection","ACCOUNT RISK",22,66,UI_MUTED,7);
   MakeLabel("Exposure","",22,80,UI_TEXT,9);
   MakeDivider("Divider2",102);

   // Market context directly below account risk.
   MakeLabel("MarketSection","MARKET",22,110,UI_MUTED,7);
   MakeLabel("Symbol","",22,124,UI_TEXT,9);
   MakeDivider("Divider3",146);

   // Plan: direction + type, then risk inputs, then tools
   MakeLabel("PlanSection","PLAN",22,154,UI_MUTED,7);
   MakeButton("Side","BUY",22,168,134,24);
   MakeButton("Order","MARKET",164,168,134,24);
   MakeButton("RiskMode","RISK %",22,200,104,24);
   MakeEdit(EDIT_RISK,DoubleToString(risk_value,2),132,200,70,24);
   MakeLabel("RRCaption","R:R",212,206,UI_TEXT);
   MakeEdit(EDIT_RR,DoubleToString(desired_rr,2),240,200,58,24);
   MakeButton("PickSL","PICK SL",22,232,134,24);
   MakeButton("Reset","RESET",164,232,134,24);
   MakeLabel("Metrics","",22,264,UI_TEXT,9);
   MakeDivider("Divider4",290);

   // Execute
   MakeButton("Execute","ARM ORDER",22,300,276,30);
   MakeLabel("Status","Ready",22,338,UI_MUTED,8);

   double mid=MidPrice();
   MakeLine(LINE_E,mid,UI_ENTRY,STYLE_DOT);
   ObjectSetInteger(0,LINE_E,OBJPROP_WIDTH,1);
   MakeLine(LINE_S,mid*0.995,UI_STOP,STYLE_DASH);
   MakeLine(LINE_T,mid*1.010,UI_TARGET,STYLE_DASH);
   MakeLineLabel(LABEL_E,UI_ENTRY);
   MakeLineLabel(LABEL_S,UI_STOP);
   MakeLineLabel(LABEL_T,UI_TARGET);
   if(!RestorePlanState()) ResetLines();
   ChartSetInteger(0,CHART_EVENT_MOUSE_MOVE,true);
   SetExpanded(expanded);
   RefreshPanel();
   EventSetTimer(1); // update account, spread, and market entry once per second
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   SavePanelState();
   SavePlanState();
   EventKillTimer();
   ObjectsDeleteAll(0,PFX); // only our SRP_ objects
   ChartRedraw();
  }

void OnTick() { RefreshPanel(); }
void OnTimer(){ RefreshPanel(); }

void OnChartEvent(const int id,const long &lparam,const double &dparam,
                  const string &sparam)
  {
   if(id==CHARTEVENT_MOUSE_MOVE && picking_sl)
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

   // A chart click confirms the candle currently outlined by PICK SL.
   if(id==CHARTEVENT_CLICK && picking_sl && hover_shift>=0)
     {
      ApplyCandleStop(hover_shift);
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
      desired_rr=CurrentRR();
      ObjectSetString(0,EDIT_RR,OBJPROP_TEXT,DoubleToString(desired_rr,2));
      AutoPendingMode(); // Limit vs Stop follows where the entry line now sits
      SavePlanState();
      CancelCandlePick();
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
   if(id==CHARTEVENT_OBJECT_ENDEDIT && sparam==EDIT_RR)
     {
      double v=StringToDouble(ObjectGetString(0,EDIT_RR,OBJPROP_TEXT));
      if(v>0.0) desired_rr=v;
      ObjectSetString(0,EDIT_RR,OBJPROP_TEXT,DoubleToString(desired_rr,2));
      PutTargetAtRR();
      SavePlanState();
      Disarm("R:R changed - target moved");
     }

   if(id!=CHARTEVENT_OBJECT_CLICK) { RefreshPanel(); return; }

   if(sparam==PFX+"Collapse") SetExpanded(!expanded);
   else if(sparam==PFX+"Side")
     {
      is_buy=!is_buy;
      CancelCandlePick();
      ResetLines();
      Disarm("Side reset");
     }
   else if(sparam==PFX+"Order")
     {
      order_mode=(order_mode+1)%3;
      CancelCandlePick();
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
   else if(sparam==PFX+"Reset")
     {
      desired_rr=3.0; // Reset restores the default 3R target
      ObjectSetString(0,EDIT_RR,OBJPROP_TEXT,DoubleToString(desired_rr,2));
      CancelCandlePick();
      ResetLines();
      Disarm("Reset to 3R");
     }
   else if(sparam==PFX+"PickSL")
     {
      if(picking_sl) CancelCandlePick();
      else
        {
         picking_sl=true;
         hover_shift=-1;
         SetText("PickSL","CANCEL");
         Disarm(is_buy ? "BUY: arrow below candle" : "SELL: arrow above candle");
        }
     }
   else if(sparam==PFX+"Execute")
     {
      if(!armed)
        {
         string why="";
         double lots=CalculateLots(entry_price,stop_price);
         if(!GeometryIsValid(why))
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
            SetText("Execute","CLICK AGAIN TO PLACE");
            ObjectSetInteger(0,PFX+"Execute",OBJPROP_BGCOLOR,UI_ENTRY);
            ObjectSetInteger(0,PFX+"Execute",OBJPROP_COLOR,clrWhite);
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
