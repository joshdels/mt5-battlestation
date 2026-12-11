//+------------------------------------------------------------------+
//| TradeEvaluatorAgent.mqh                                          |
//| Read-only history journal, chart reviewer, and dashboard export. |
//+------------------------------------------------------------------+
#ifndef BS_TRADE_EVALUATOR_AGENT_MQH
#define BS_TRADE_EVALUATOR_AGENT_MQH

struct EvaluatedTrade
  {
   long              position_id;
   string            symbol;
   bool              is_buy;
   datetime          entry_time;
   datetime          exit_time;
   double            entry_price;
   double            exit_price;
   double            entry_volume;
   double            exit_volume;
   double            gross_profit;
   double            commission;
   double            swap;
   double            fee;
   double            net_profit;
   double            first_sl;
   double            first_tp;
   double            initial_risk;
   string            sl_confidence;
   long              magic;
   string            comment;
  };

class TradeEvaluatorAgent
  {
private:
   const string      m_prefix;
   EvaluatedTrade    m_trades[];
   int               m_selected;
   bool              m_expanded;
   int               m_days;
   int               m_max_drawings;
   datetime          m_last_refresh;
   long              m_login;

   string SlKey(const long position_id) const
     { return StringFormat("BS_TE.%I64d.%I64d.SL",m_login,position_id); }

   string TpKey(const long position_id) const
     { return StringFormat("BS_TE.%I64d.%I64d.TP",m_login,position_id); }

   string RiskKey(const long position_id) const
     { return StringFormat("BS_TE.%I64d.%I64d.R",m_login,position_id); }

   string ConfidenceKey(const long position_id) const
     { return StringFormat("BS_TE.%I64d.%I64d.C",m_login,position_id); }

   int FindTrade(const long position_id)
     {
      for(int i=0;i<ArraySize(m_trades);i++)
         if(m_trades[i].position_id==position_id) return i;
      return -1;
     }

   int EnsureTrade(const long position_id,const string symbol)
     {
      int found=FindTrade(position_id);
      if(found>=0) return found;
      int n=ArraySize(m_trades);
      ArrayResize(m_trades,n+1);
      ZeroMemory(m_trades[n]);
      m_trades[n].position_id=position_id;
      m_trades[n].symbol=symbol;
      m_trades[n].sl_confidence="unknown";
      return n;
     }

   double DealNumber(const ulong ticket,const ENUM_DEAL_PROPERTY_DOUBLE property)
     { return HistoryDealGetDouble(ticket,property); }

   void RecoverInitialPlan(EvaluatedTrade &trade,const ulong order_ticket)
     {
      if(GlobalVariableCheck(SlKey(trade.position_id)))
        {
         trade.first_sl=GlobalVariableGet(SlKey(trade.position_id));
         trade.first_tp=GlobalVariableCheck(TpKey(trade.position_id))
                        ? GlobalVariableGet(TpKey(trade.position_id)) : 0.0;
         trade.initial_risk=GlobalVariableCheck(RiskKey(trade.position_id))
                            ? GlobalVariableGet(RiskKey(trade.position_id)) : 0.0;
         double c=GlobalVariableCheck(ConfidenceKey(trade.position_id))
                  ? GlobalVariableGet(ConfidenceKey(trade.position_id)) : 1.0;
         trade.sl_confidence=(c>=2.0 ? "captured" : "recovered");
         return;
        }

      if(order_ticket==0 || !HistoryOrderSelect(order_ticket)) return;
      double sl=HistoryOrderGetDouble(order_ticket,ORDER_SL);
      double tp=HistoryOrderGetDouble(order_ticket,ORDER_TP);
      if(sl<=0.0) return;
      trade.first_sl=sl;
      trade.first_tp=tp;
      trade.sl_confidence="recovered";
      GlobalVariableSet(SlKey(trade.position_id),sl);
      GlobalVariableSet(TpKey(trade.position_id),tp);
      GlobalVariableSet(ConfidenceKey(trade.position_id),1.0);
     }

   void CalculateRisk(EvaluatedTrade &trade)
     {
      if(trade.initial_risk>0.0 || trade.first_sl<=0.0 ||
         trade.entry_price<=0.0 || trade.entry_volume<=0.0) return;
      double result=0.0;
      ENUM_ORDER_TYPE type=trade.is_buy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
      if(OrderCalcProfit(type,trade.symbol,trade.entry_volume,
                         trade.entry_price,trade.first_sl,result))
         trade.initial_risk=MathAbs(result);
     }

   void SortTrades()
     {
      int n=ArraySize(m_trades);
      for(int i=0;i<n-1;i++)
         for(int j=i+1;j<n;j++)
            if(m_trades[j].exit_time<m_trades[i].exit_time)
              {
               EvaluatedTrade temp=m_trades[i];
               m_trades[i]=m_trades[j];
               m_trades[j]=temp;
              }
     }

   string CsvSafe(string value) const
     {
      StringReplace(value,"\r"," ");
      StringReplace(value,"\n"," ");
      return value;
     }

   bool ExportCsv()
     {
      string folder="Battlestation\\TradeEvaluator";
      FolderCreate(folder,FILE_COMMON);
      string name=folder+"\\trades.csv";
      int handle=FileOpen(name,FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_COMMON,',',CP_UTF8);
      if(handle==INVALID_HANDLE)
        {
         PrintFormat("[TradeEvaluator] Cannot export %s, error %d",name,GetLastError());
         return false;
        }
      FileWrite(handle,"schema_version","account_login","account_currency",
                "position_id","symbol","side","entry_time","exit_time",
                "entry_price","exit_price","volume","gross_profit",
                "commission","swap","fee","net_profit","first_sl",
                "first_tp","sl_confidence","initial_risk","realized_r",
                "magic","comment");
      string currency=AccountInfoString(ACCOUNT_CURRENCY);
      for(int i=0;i<ArraySize(m_trades);i++)
        {
         EvaluatedTrade t=m_trades[i];
         double realized_r=(t.initial_risk>0.0 ? t.net_profit/t.initial_risk : 0.0);
         FileWrite(handle,1,m_login,currency,t.position_id,t.symbol,
                   t.is_buy ? "BUY" : "SELL",
                   TimeToString(t.entry_time,TIME_DATE|TIME_SECONDS),
                   TimeToString(t.exit_time,TIME_DATE|TIME_SECONDS),
                   DoubleToString(t.entry_price,(int)SymbolInfoInteger(t.symbol,SYMBOL_DIGITS)),
                   DoubleToString(t.exit_price,(int)SymbolInfoInteger(t.symbol,SYMBOL_DIGITS)),
                   DoubleToString(t.entry_volume,4),DoubleToString(t.gross_profit,2),
                   DoubleToString(t.commission,2),DoubleToString(t.swap,2),
                   DoubleToString(t.fee,2),DoubleToString(t.net_profit,2),
                   DoubleToString(t.first_sl,(int)SymbolInfoInteger(t.symbol,SYMBOL_DIGITS)),
                   DoubleToString(t.first_tp,(int)SymbolInfoInteger(t.symbol,SYMBOL_DIGITS)),
                   t.sl_confidence,DoubleToString(t.initial_risk,2),
                   t.initial_risk>0.0 ? DoubleToString(realized_r,4) : "",
                   t.magic,CsvSafe(t.comment));
        }
      FileClose(handle);
      return true;
     }

   void SetObjectCommon(const string name,const bool selectable=false)
     {
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,selectable);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
      ObjectSetInteger(0,name,OBJPROP_ZORDER,selectable ? 2100 : 2010);
     }

   void MakePanelRect(const string id,const int x,const int y,const int w,const int h,
                      const color background)
     {
      string name=m_prefix+id;
      ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_RIGHT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
      ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
      ObjectSetInteger(0,name,OBJPROP_XSIZE,w);
      ObjectSetInteger(0,name,OBJPROP_YSIZE,h);
      ObjectSetInteger(0,name,OBJPROP_BGCOLOR,background);
      ObjectSetInteger(0,name,OBJPROP_COLOR,C'120,120,120');
      ObjectSetInteger(0,name,OBJPROP_BORDER_TYPE,BORDER_FLAT);
      SetObjectCommon(name,false);
      ObjectSetInteger(0,name,OBJPROP_ZORDER,2000);
     }

   void MakeLabel(const string id,const string text,const int x,const int y,
                  const color clr=C'32,32,32',const int size=9)
     {
      string name=m_prefix+id;
      ObjectCreate(0,name,OBJ_LABEL,0,0,0);
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_RIGHT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_RIGHT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
      ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
      ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
      ObjectSetInteger(0,name,OBJPROP_FONTSIZE,size);
      ObjectSetString(0,name,OBJPROP_FONT,"Tahoma");
      ObjectSetString(0,name,OBJPROP_TEXT,text);
      SetObjectCommon(name,false);
     }

   void MakeButton(const string id,const string text,const int x,const int y,
                   const int w,const int h)
     {
      string name=m_prefix+id;
      ObjectCreate(0,name,OBJ_BUTTON,0,0,0);
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_RIGHT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
      ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
      ObjectSetInteger(0,name,OBJPROP_XSIZE,w);
      ObjectSetInteger(0,name,OBJPROP_YSIZE,h);
      ObjectSetInteger(0,name,OBJPROP_BGCOLOR,C'240,240,240');
      ObjectSetInteger(0,name,OBJPROP_COLOR,C'32,32,32');
      ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,C'128,128,128');
      ObjectSetInteger(0,name,OBJPROP_FONTSIZE,8);
      ObjectSetString(0,name,OBJPROP_FONT,"Tahoma");
      ObjectSetString(0,name,OBJPROP_TEXT,text);
      SetObjectCommon(name,true);
     }

   void CreatePanel()
     {
      ObjectsDeleteAll(0,m_prefix+"P_");
      int height=m_expanded ? 158 : 28;
      MakePanelRect("P_BG",8,8,286,height,C'232,232,232');
      MakePanelRect("P_HEAD",8,8,286,28,C'10,36,106');
      MakeLabel("P_TITLE","TRADE EVALUATOR",53,14,clrWhite,9);
      MakeButton("P_TOGGLE",m_expanded ? "-" : "+",16,12,28,20);
      if(!m_expanded) return;
      MakeLabel("P_SUMMARY","Loading history...",20,44,C'32,32,32',9);
      MakeLabel("P_DETAIL","Select a completed trade",20,63,C'70,70,70',8);
      MakeButton("P_PREV","< PREV",190,88,84,24);
      MakeButton("P_NEXT","NEXT >",102,88,84,24);
      MakeButton("P_DRAW","DRAW TRADE",190,118,84,24);
      MakeButton("P_CLEAR","CLEAR",102,118,84,24);
      MakeLabel("P_HINT","Dashboard data refreshes automatically",20,148,C'90,90,90',7);
     }

   void RefreshPanelText()
     {
      if(!m_expanded) return;
      int total=ArraySize(m_trades);
      double net=0.0;
      int wins=0;
      for(int i=0;i<total;i++)
        {
         net+=m_trades[i].net_profit;
         if(m_trades[i].net_profit>0.0) wins++;
        }
      string currency=AccountInfoString(ACCOUNT_CURRENCY);
      ObjectSetString(0,m_prefix+"P_SUMMARY",OBJPROP_TEXT,
                      StringFormat("%d trades | Net %.2f %s | Wins %d",total,net,currency,wins));
      if(total<=0 || m_selected<0 || m_selected>=total)
        {
         ObjectSetString(0,m_prefix+"P_DETAIL",OBJPROP_TEXT,"No completed trades in selected history");
         return;
        }
      EvaluatedTrade t=m_trades[m_selected];
      string r=t.initial_risk>0.0 ? StringFormat(" | %.2fR",t.net_profit/t.initial_risk) : " | R n/a";
      ObjectSetString(0,m_prefix+"P_DETAIL",OBJPROP_TEXT,
                      StringFormat("%d/%d %s %s | %.2f%s",m_selected+1,total,t.symbol,
                                   t.is_buy ? "BUY" : "SELL",t.net_profit,r));
     }

   void MakePriceLine(const string id,const datetime from,const datetime to,
                      const double price,const color clr,const ENUM_LINE_STYLE style,
                      const int width=1)
     {
      string name=m_prefix+"D_"+id;
      ObjectCreate(0,name,OBJ_TREND,0,from,price,to,price);
      ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
      ObjectSetInteger(0,name,OBJPROP_STYLE,style);
      ObjectSetInteger(0,name,OBJPROP_WIDTH,width);
      ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_BACK,true);
      ObjectSetInteger(0,name,OBJPROP_ZORDER,20);
     }

   void MakeZone(const string id,const datetime from,const datetime to,
                 const double p1,const double p2,const color clr)
     {
      string name=m_prefix+"D_"+id;
      ObjectCreate(0,name,OBJ_RECTANGLE,0,from,p1,to,p2);
      ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
      ObjectSetInteger(0,name,OBJPROP_FILL,true);
      ObjectSetInteger(0,name,OBJPROP_BACK,true);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_ZORDER,10);
     }

   void MakeMarker(const string id,const datetime when,const double price,
                   const string text,const color clr,const ENUM_ANCHOR_POINT anchor)
     {
      string name=m_prefix+"D_"+id;
      ObjectCreate(0,name,OBJ_TEXT,0,when,price);
      ObjectSetString(0,name,OBJPROP_TEXT,text);
      ObjectSetString(0,name,OBJPROP_FONT,"Tahoma");
      ObjectSetInteger(0,name,OBJPROP_FONTSIZE,8);
      ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
      ObjectSetInteger(0,name,OBJPROP_ANCHOR,anchor);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
      ObjectSetInteger(0,name,OBJPROP_ZORDER,21);
     }

   void DrawSelected()
     {
      ObjectsDeleteAll(0,m_prefix+"D_");
      if(m_selected<0 || m_selected>=ArraySize(m_trades)) return;
      EvaluatedTrade t=m_trades[m_selected];
      if(t.symbol!=_Symbol)
        {
         PrintFormat("[TradeEvaluator] Selected %s trade. Open that symbol to draw it.",t.symbol);
         ObjectSetString(0,m_prefix+"P_DETAIL",OBJPROP_TEXT,
                         StringFormat("Open %s chart, then click DRAW TRADE",t.symbol));
         return;
        }
      datetime end=t.exit_time;
      if(end<=t.entry_time) end=t.entry_time+PeriodSeconds(_Period)*4;
      color result=t.net_profit>0.0 ? C'190,235,200' :
                   (t.net_profit<0.0 ? C'245,195,195' : C'215,215,215');
      MakeZone("RESULT",t.entry_time,end,t.entry_price,t.exit_price,result);
      if(t.first_sl>0.0)
        {
         MakeZone("RISK",t.entry_time,end,t.entry_price,t.first_sl,C'248,210,210');
         MakePriceLine("SL",t.entry_time,end,t.first_sl,C'220,20,60',STYLE_SOLID,2);
        }
      if(t.first_tp>0.0)
        {
         MakeZone("REWARD",t.entry_time,end,t.entry_price,t.first_tp,C'205,225,250');
         MakePriceLine("TP",t.entry_time,end,t.first_tp,C'30,144,255',STYLE_DASH,1);
        }
      MakePriceLine("ENTRY",t.entry_time,end,t.entry_price,C'70,70,70',STYLE_SOLID,2);
      MakePriceLine("EXIT",t.entry_time,end,t.exit_price,result,STYLE_DOT,1);
      string r=t.initial_risk>0.0 ? StringFormat(" %.2fR",t.net_profit/t.initial_risk) : "";
      MakeMarker("IN",t.entry_time,t.entry_price,t.is_buy ? "BUY" : "SELL",
                 C'40,40,40',t.is_buy ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER);
      MakeMarker("OUT",t.exit_time,t.exit_price,StringFormat("EXIT %.2f%s",t.net_profit,r),
                 t.net_profit>=0.0 ? C'0,120,60' : C'190,30,45',
                 t.is_buy ? ANCHOR_RIGHT_UPPER : ANCHOR_RIGHT_LOWER);
      ChartNavigate(0,CHART_END,0);
      ChartRedraw();
     }

public:
                     TradeEvaluatorAgent(const int history_days,const int max_drawings):
                     m_prefix("TE_"),m_selected(-1),m_expanded(true),
                     m_days(history_days),m_max_drawings(max_drawings),
                     m_last_refresh(0),m_login(0) {}

   bool OnInit()
     {
      m_login=AccountInfoInteger(ACCOUNT_LOGIN);
      m_expanded=(!GlobalVariableCheck("BS_TE.PanelExpanded") ||
                  GlobalVariableGet("BS_TE.PanelExpanded")>0.5);
      CreatePanel();
      RefreshHistory(true);
      return true;
     }

   void OnDeinit()
     {
      GlobalVariableSet("BS_TE.PanelExpanded",m_expanded ? 1.0 : 0.0);
      ObjectsDeleteAll(0,m_prefix);
      ChartRedraw();
     }

   void CaptureTransaction(const MqlTradeTransaction &transaction)
     {
      if(transaction.position<=0) return;
      long position_id=(long)transaction.position;
      bool entry_event=false;
      ulong order_ticket=transaction.order;
      if(transaction.deal>0 && HistoryDealSelect(transaction.deal))
        {
         ENUM_DEAL_ENTRY entry=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(transaction.deal,DEAL_ENTRY);
         entry_event=(entry==DEAL_ENTRY_IN || entry==DEAL_ENTRY_INOUT);
         long historical_position=(long)HistoryDealGetInteger(transaction.deal,DEAL_POSITION_ID);
         if(historical_position>0) position_id=historical_position;
         order_ticket=(ulong)HistoryDealGetInteger(transaction.deal,DEAL_ORDER);
        }
      if(!entry_event || GlobalVariableCheck(SlKey(position_id))) return;
      double sl=0.0,tp=0.0;
      if(order_ticket>0 && HistoryOrderSelect(order_ticket))
        {
         sl=HistoryOrderGetDouble(order_ticket,ORDER_SL);
         tp=HistoryOrderGetDouble(order_ticket,ORDER_TP);
        }
      if(sl<=0.0 && PositionSelectByTicket((ulong)transaction.position))
        {
         sl=PositionGetDouble(POSITION_SL);
         tp=PositionGetDouble(POSITION_TP);
        }
      if(sl>0.0)
        {
         GlobalVariableSet(SlKey(position_id),sl);
         GlobalVariableSet(TpKey(position_id),tp);
         GlobalVariableSet(ConfidenceKey(position_id),2.0);
        }
      RefreshHistory(true);
     }

   void RefreshHistory(const bool force=false)
     {
      datetime now=TimeCurrent();
      if(!force && now-m_last_refresh<5) return;
      m_last_refresh=now;
      ArrayFree(m_trades);
      datetime from=(m_days<=0 ? 0 : now-(datetime)m_days*86400);
      if(!HistorySelect(from,now))
        {
         PrintFormat("[TradeEvaluator] HistorySelect failed: %d",GetLastError());
         RefreshPanelText();
         return;
        }

      int deals=HistoryDealsTotal();
      for(int d=0;d<deals;d++)
        {
         ulong ticket=HistoryDealGetTicket(d);
         if(ticket==0) continue;
         ENUM_DEAL_TYPE type=(ENUM_DEAL_TYPE)HistoryDealGetInteger(ticket,DEAL_TYPE);
         if(type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL) continue;
         long position_id=(long)HistoryDealGetInteger(ticket,DEAL_POSITION_ID);
         if(position_id<=0) continue;
         string symbol=HistoryDealGetString(ticket,DEAL_SYMBOL);
         int index=EnsureTrade(position_id,symbol);
         ENUM_DEAL_ENTRY entry=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(ticket,DEAL_ENTRY);
         double volume=DealNumber(ticket,DEAL_VOLUME);
         double price=DealNumber(ticket,DEAL_PRICE);
         datetime when=(datetime)HistoryDealGetInteger(ticket,DEAL_TIME);
         bool opens=(entry==DEAL_ENTRY_IN || entry==DEAL_ENTRY_INOUT);
         bool closes=(entry==DEAL_ENTRY_OUT || entry==DEAL_ENTRY_OUT_BY || entry==DEAL_ENTRY_INOUT);
         if(opens)
           {
            double old_volume=m_trades[index].entry_volume;
            m_trades[index].entry_price=(old_volume+volume>0.0)
               ? (m_trades[index].entry_price*old_volume+price*volume)/(old_volume+volume) : price;
            m_trades[index].entry_volume+=volume;
            if(m_trades[index].entry_time==0 || when<m_trades[index].entry_time)
               m_trades[index].entry_time=when;
            m_trades[index].is_buy=(type==DEAL_TYPE_BUY);
            m_trades[index].magic=(long)HistoryDealGetInteger(ticket,DEAL_MAGIC);
            if(m_trades[index].comment=="")
               m_trades[index].comment=HistoryDealGetString(ticket,DEAL_COMMENT);
            RecoverInitialPlan(m_trades[index],(ulong)HistoryDealGetInteger(ticket,DEAL_ORDER));
           }
         if(closes)
           {
            double old_exit=m_trades[index].exit_volume;
            m_trades[index].exit_price=(old_exit+volume>0.0)
               ? (m_trades[index].exit_price*old_exit+price*volume)/(old_exit+volume) : price;
            m_trades[index].exit_volume+=volume;
            if(when>m_trades[index].exit_time) m_trades[index].exit_time=when;
           }
         m_trades[index].gross_profit+=DealNumber(ticket,DEAL_PROFIT);
         m_trades[index].commission+=DealNumber(ticket,DEAL_COMMISSION);
         m_trades[index].swap+=DealNumber(ticket,DEAL_SWAP);
         m_trades[index].fee+=DealNumber(ticket,DEAL_FEE);
        }

      for(int i=ArraySize(m_trades)-1;i>=0;i--)
        {
         m_trades[i].net_profit=m_trades[i].gross_profit+m_trades[i].commission+
                                m_trades[i].swap+m_trades[i].fee;
         bool closed=(m_trades[i].entry_volume>0.0 &&
                      m_trades[i].exit_volume+0.0000001>=m_trades[i].entry_volume);
         if(!closed)
           {
            for(int j=i;j<ArraySize(m_trades)-1;j++) m_trades[j]=m_trades[j+1];
            ArrayResize(m_trades,ArraySize(m_trades)-1);
            continue;
           }
         CalculateRisk(m_trades[i]);
        }
      SortTrades();
      if(ArraySize(m_trades)>0)
        {
         if(m_selected<0) m_selected=ArraySize(m_trades)-1;
         if(m_selected>=ArraySize(m_trades)) m_selected=ArraySize(m_trades)-1;
        }
      else m_selected=-1;
      ExportCsv();
      RefreshPanelText();
      ChartRedraw();
     }

   void OnTimer() { RefreshHistory(false); }

   void OnChartEvent(const int id,const string object_name)
     {
      if(id!=CHARTEVENT_OBJECT_CLICK || StringFind(object_name,m_prefix+"P_")!=0) return;
      ObjectSetInteger(0,object_name,OBJPROP_STATE,false);
      if(object_name==m_prefix+"P_TOGGLE")
        {
         m_expanded=!m_expanded;
         CreatePanel();
         RefreshPanelText();
        }
      else if(object_name==m_prefix+"P_PREV" && ArraySize(m_trades)>0)
        {
         m_selected=(m_selected<=0 ? ArraySize(m_trades)-1 : m_selected-1);
         RefreshPanelText();
         DrawSelected();
        }
      else if(object_name==m_prefix+"P_NEXT" && ArraySize(m_trades)>0)
        {
         m_selected=(m_selected+1)%ArraySize(m_trades);
         RefreshPanelText();
         DrawSelected();
        }
      else if(object_name==m_prefix+"P_DRAW") DrawSelected();
      else if(object_name==m_prefix+"P_CLEAR")
        {
         ObjectsDeleteAll(0,m_prefix+"D_");
         ChartRedraw();
        }
     }
  };

#endif
