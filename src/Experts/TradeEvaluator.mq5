//+------------------------------------------------------------------+
//| TradeEvaluator.mq5                                               |
//| Local, read-only account journal and chart trade reviewer.       |
//+------------------------------------------------------------------+
#property copyright "MT5 Battlestation"
#property version   "1.00"
#property strict

#include <Battlestation/Agents/TradeEvaluator/TradeEvaluatorAgent.mqh>

input int InpHistoryDays = 365; // Completed-trade history; 0 = all available
input int InpMaxDrawings = 200; // Reserved safety cap for multi-trade view

TradeEvaluatorAgent evaluator(InpHistoryDays,InpMaxDrawings);

int OnInit()
  {
   if(!evaluator.OnInit()) return INIT_FAILED;
   EventSetTimer(5);
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   evaluator.OnDeinit();
  }

void OnTick() {}
void OnTimer() { evaluator.OnTimer(); }

void OnTradeTransaction(const MqlTradeTransaction &transaction,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   evaluator.CaptureTransaction(transaction);
  }

void OnChartEvent(const int id,const long &lparam,const double &dparam,
                  const string &sparam)
  {
   evaluator.OnChartEvent(id,sparam);
  }
