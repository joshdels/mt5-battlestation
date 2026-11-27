//+------------------------------------------------------------------+
//| IAgent.mqh  -  the "stud" every Lego brick shares                 |
//|                                                                  |
//| An Agent is ONE self-contained feature (spread meter, pattern    |
//| highlighter, risk calc, RR tool...). The host EA never knows     |
//| what an agent does internally - it only calls these 5 methods.   |
//| That is the whole trick: uniform plug, swappable bricks.         |
//+------------------------------------------------------------------+
#ifndef BS_IAGENT_MQH
#define BS_IAGENT_MQH

#include "Context.mqh"

class IAgent
  {
public:
   virtual            ~IAgent() {}

   // Human-readable id, also used as object-name prefix on the chart.
   virtual string     Name() const = 0;

   // Called once when the EA boots. Return false to abort loading.
   virtual bool       OnInit(Context *ctx) = 0;

   // Called on every tick (new price). Cheap work only.
   virtual void       OnTick(Context *ctx) = 0;

   // Called on every chart event (mouse, drag, object move, keys).
   // id/lparam/dparam/sparam are MT5's raw OnChartEvent args.
   virtual void       OnChartEvt(Context *ctx,
                                 const int id,
                                 const long &lparam,
                                 const double &dparam,
                                 const string &sparam) = 0;

   // Called once on shutdown - delete your chart objects here.
   virtual void       OnDeinit(Context *ctx) = 0;
  };

#endif
