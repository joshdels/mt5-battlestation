//+------------------------------------------------------------------+
//| SimpleRiskPanel.mq5                                              |
//| A beginner-friendly MT5 risk panel and draggable R:R tool.       |
//|                                                                  |
//| IMPORTANT: "Risk" means the planned loss if Stop Loss is hit.   |
//| It is NOT margin, position value, or guaranteed maximum loss.    |
//| Slippage, gaps, commissions, and swaps can change the real loss. |
//+------------------------------------------------------------------+
#property copyright "MT5 Battlestation"
#property version   "1.00"
#property strict

#include <Trade/Trade.mqh>

// These inputs appear when you attach the EA to a chart.
input double InpRiskPercent = 1.0;       // Starting risk: % of balance
input double InpRiskMoney   = 100.0;     // Starting fixed-money risk
input double InpStartRR     = 2.0;       // Starting target: 2R
input bool   InpUseBalance  = true;      // true=balance, false=equity
input ulong  InpMagic       = 26011201;  // Identifies this EA's orders
input int    InpDeviation   = 20;        // Market-order slippage in points

//--- One trade object is enough for all market and pending orders.
CTrade trade;

//--- Chart-object names. A unique prefix avoids touching your drawings.
const string PFX       = "SRP_";
const string LINE_E    = "SRP_Entry";
const string LINE_S    = "SRP_Stop";
const string LINE_T    = "SRP_Target";
const string EDIT_RISK = "SRP_RiskEdit";
const string EDIT_RR   = "SRP_RREdit";

//--- Small state machine for the panel.
bool   use_percent = true;     // percent risk or fixed account-currency risk
bool   is_buy      = true;     // buy plan or sell plan
int    order_mode  = 0;        // 0=Market, 1=Limit, 2=Stop
bool   armed       = false;    // first click arms; second click sends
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
               const color clr=clrBlack,const int size=9)
  {
   string name=PFX+id;
   ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,size);
   ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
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
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,clrSilver);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clrBlack);
   ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,clrGray);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,9);
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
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
   ObjectSetInteger(0,name,OBJPROP_COLOR,clrBlack);
   ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,clrGray);
   ObjectSetInteger(0,name,OBJPROP_ALIGN,ALIGN_CENTER);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,9);
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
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
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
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
   double mid=MidPrice();
   double span=(ChartGetDouble(0,CHART_PRICE_MAX)-ChartGetDouble(0,CHART_PRICE_MIN));
   if(span<=0.0) span=mid*0.01;
   entry_price=NPrice(mid);
   stop_price =NPrice(is_buy ? mid-span*0.10 : mid+span*0.10);
   target_price=NPrice(is_buy ? mid+span*0.20 : mid-span*0.20);
   ObjectSetDouble(0,LINE_E,OBJPROP_PRICE,entry_price);
   ObjectSetDouble(0,LINE_S,OBJPROP_PRICE,stop_price);
   ObjectSetDouble(0,LINE_T,OBJPROP_PRICE,target_price);
   armed=false;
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

//+------------------------------------------------------------------+
//| Panel refresh                                                    |
//+------------------------------------------------------------------+
void SetText(const string id,const string text)
  { ObjectSetString(0,PFX+id,OBJPROP_TEXT,text); }

void Disarm(const string status="Ready")
  {
   armed=false;
   SetText("Execute","ARM ORDER");
   ObjectSetInteger(0,PFX+"Execute",OBJPROP_BGCOLOR,clrSilver);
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
   string risk_suffix=use_percent ? "%" : " "+currency;
   string side=is_buy ? "BUY" : "SELL";
   string why="";
   bool valid=GeometryIsValid(why);

   SetText("Account",StringFormat("Account: %.2f %s  |  %s",
           AccountInfoDouble(InpUseBalance?ACCOUNT_BALANCE:ACCOUNT_EQUITY),
           currency,InpUseBalance?"Balance":"Equity"));
   SetText("Symbol",StringFormat("Symbol: %s   Spread: %d pts",_Symbol,
           (int)SymbolInfoInteger(_Symbol,SYMBOL_SPREAD)));
   SetText("Side",side);
   SetText("Order",ModeText());
   SetText("RiskMode",use_percent?"RISK %":"RISK MONEY");
   SetText("RiskCaption","Risk ("+risk_suffix+")");
   SetText("Metrics",StringFormat("Lot: %.*f   Risk: %.2f %s   R:R 1:%.2f",
           VolumeDigits(SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP)),lots,
           estimated_loss,currency,CurrentRR()));

   if(!valid) SetText("Status",why);
   else if(lots<=0.0) SetText("Status","Risk too small / stop invalid for minimum lot");
   else if(!armed) SetText("Status","Ready - drag lines, then arm");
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
     { Disarm("Enable Algo Trading to place orders"); return; }
   if(!GeometryIsValid(why)) { Disarm(why); return; }

   double actual_entry=(order_mode==0)
      ? SymbolInfoDouble(_Symbol,is_buy?SYMBOL_ASK:SYMBOL_BID)
      : entry_price;
   double lots=CalculateLots(actual_entry,stop_price);
   if(lots<=0.0) { Disarm("No safe broker-valid lot size"); return; }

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

   if(sent)
      Disarm(StringFormat("Placed %s %s, lot %.*f",is_buy?"BUY":"SELL",
             ModeText(),VolumeDigits(SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP)),lots));
   else
      Disarm("Broker rejected: "+trade.ResultRetcodeDescription());
  }

//+------------------------------------------------------------------+
//| Standard Expert Advisor events                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(InpDeviation);
   trade.SetTypeFillingBySymbol(_Symbol);
   risk_value=InpRiskPercent;
   desired_rr=MathMax(0.1,InpStartRR);

   // Silver, compact background matching the simple MT5 chart colors.
   ObjectCreate(0,PFX+"Panel",OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_XDISTANCE,10);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_YDISTANCE,25);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_XSIZE,360);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_YSIZE,248);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_BGCOLOR,clrSilver);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_BORDER_COLOR,clrGray);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,PFX+"Panel",OBJPROP_HIDDEN,true);

   MakeLabel("Title","SIMPLE RISK PANEL",22,35,clrBlack,11);
   MakeLabel("Account","",22,58);
   MakeLabel("Symbol","",22,76);
   MakeButton("Side","BUY",22,98,70,24);
   MakeButton("Order","MARKET",98,98,75,24);
   MakeButton("RiskMode","RISK %",179,98,92,24);
   MakeButton("Reset","RESET",277,98,75,24);
   MakeLabel("RiskCaption","Risk (%)",22,132);
   MakeEdit(EDIT_RISK,DoubleToString(risk_value,2),94,127,72,23);
   MakeLabel("RRCaption","Target R:R",180,132);
   MakeEdit(EDIT_RR,DoubleToString(desired_rr,2),270,127,82,23);
   MakeLabel("Metrics","",22,160,clrBlack,10);
   MakeButton("Execute","ARM ORDER",22,184,330,28);
   MakeLabel("Status","Ready",22,222,clrBlack,8);
   MakeLabel("Hint","Drag ENTRY / STOP / TARGET lines on chart",22,240,clrDimGray,8);

   double mid=MidPrice();
   MakeLine(LINE_E,mid,clrDodgerBlue,STYLE_SOLID);
   MakeLine(LINE_S,mid*0.995,clrRed,STYLE_DASH);
   MakeLine(LINE_T,mid*1.010,clrGreen,STYLE_DASH);
   ResetLines();
   RefreshPanel();
   EventSetTimer(1); // update account, spread, and market entry once per second
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0,PFX); // only our SRP_ objects
   ChartRedraw();
  }

void OnTick() { RefreshPanel(); }
void OnTimer(){ RefreshPanel(); }

void OnChartEvent(const int id,const long &lparam,const double &dparam,
                  const string &sparam)
  {
   // Read prices after any of our three lines is dragged.
   if(id==CHARTEVENT_OBJECT_DRAG &&
      (sparam==LINE_E || sparam==LINE_S || sparam==LINE_T))
     {
      entry_price=ObjectGetDouble(0,LINE_E,OBJPROP_PRICE);
      stop_price=ObjectGetDouble(0,LINE_S,OBJPROP_PRICE);
      target_price=ObjectGetDouble(0,LINE_T,OBJPROP_PRICE);
      desired_rr=CurrentRR();
      ObjectSetString(0,EDIT_RR,OBJPROP_TEXT,DoubleToString(desired_rr,2));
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
      Disarm("R:R changed - target moved");
     }

   if(id!=CHARTEVENT_OBJECT_CLICK) { RefreshPanel(); return; }

   if(sparam==PFX+"Side")
     {
      is_buy=!is_buy;
      ResetLines();
      Disarm("Side changed - lines reset");
     }
   else if(sparam==PFX+"Order")
     {
      order_mode=(order_mode+1)%3;
      Disarm("Order type changed");
     }
   else if(sparam==PFX+"RiskMode")
     {
      use_percent=!use_percent;
      risk_value=use_percent ? InpRiskPercent : InpRiskMoney;
      ObjectSetString(0,EDIT_RISK,OBJPROP_TEXT,DoubleToString(risk_value,2));
      Disarm("Risk mode changed");
     }
   else if(sparam==PFX+"Reset") ResetLines();
   else if(sparam==PFX+"Execute")
     {
      if(!armed)
        {
         string why="";
         double lots=CalculateLots(entry_price,stop_price);
         if(!GeometryIsValid(why)) Disarm(why);
         else if(lots<=0.0) Disarm("No safe broker-valid lot size");
         else
           {
            armed=true;
            SetText("Execute","CLICK AGAIN TO PLACE");
            ObjectSetInteger(0,PFX+"Execute",OBJPROP_BGCOLOR,clrOrange);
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
