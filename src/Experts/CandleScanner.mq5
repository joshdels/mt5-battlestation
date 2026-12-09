//+------------------------------------------------------------------+
//| CandleScanner.mq5                                                |
//| Separate, alert-only Battlestation Expert Advisor.               |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property description "Scans open MT5 chart tabs for closed pin bars and marks doji indecision candles."

#include <Battlestation/Core/AgentHost.mqh>
#include <Battlestation/Agents/CandleScanner/CandleScannerAgent.mqh>

input int    InpScanSeconds=10;
input bool   InpPopupAlert=true;
input bool   InpSoundAlert=true;
input bool   InpPushNotification=false;
input double InpMinWickToBody=2.0;
input double InpMinWickOfRange=0.60;
input double InpMaxOppositeWick=0.20;
input double InpMaxDojiBodyOfRange=0.10;
input int    InpPinRangeLookback=5;
input double InpMinWickVsRange=0.65;
input int    InpHighlightBars=750;   // Closed candles to mark on the chart
input int    InpHighlightDays=0;      // >0 overrides bars: trading days to mark
input int    InpVisibleRows=12;
input int    InpMaxOpenCharts=60;

AgentHost          host;
CandleScannerAgent *scanner=NULL;

int OnInit()
  {
   scanner=new CandleScannerAgent(InpPopupAlert,InpSoundAlert,
                                  InpPushNotification,InpMinWickToBody,
                                  InpMinWickOfRange,InpMaxOppositeWick,
                                  InpMaxDojiBodyOfRange,
                                  InpPinRangeLookback,InpMinWickVsRange,
                                  InpHighlightBars,InpHighlightDays,
                                  InpVisibleRows,InpMaxOpenCharts);
   host.Register(scanner);
   if(!host.Init(_Symbol)) return INIT_FAILED;
   EventSetTimer((int)MathMax(1,InpScanSeconds));
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   host.Deinit();
   scanner=NULL;
  }

void OnTick()
  {
   host.Tick();
  }

void OnTimer()
  {
   if(scanner!=NULL) scanner.OnTimer();
  }

void OnChartEvent(const int id,const long &lparam,const double &dparam,
                  const string &sparam)
  {
   host.ChartEvt(id,lparam,dparam,sparam);
  }
