//+------------------------------------------------------------------+
//| Context.mqh  -  shared state passed to every agent               |
//|                                                                  |
//| Instead of global variables, we hand each agent a Context.       |
//| Put anything agents must SHARE here (account risk %, the symbol  |
//| point value, the user's chosen risk amount, etc). One source of  |
//| truth -> agents stay decoupled.                                  |
//+------------------------------------------------------------------+
#ifndef BS_CONTEXT_MQH
#define BS_CONTEXT_MQH

class Context
  {
public:
   // --- market basics (filled once at init, refresh if symbol changes)
   string            symbol;
   double            point;          // SYMBOL_POINT
   int               digits;         // SYMBOL_DIGITS
   double            tickValue;      // SYMBOL_TRADE_TICK_VALUE
   double            tickSize;       // SYMBOL_TRADE_TICK_SIZE
   double            lotStep;        // SYMBOL_VOLUME_STEP
   double            lotMin;
   double            lotMax;

   // --- user risk settings (edited live by the RR tool / panel)
   double            riskPercent;    // e.g. 1.0 = risk 1% of balance
   double            riskMoney;      // absolute $ to risk (derived or set)
   double            entryPrice;     // RR tool entry line
   double            stopPrice;      // RR tool stop line
   double            takePrice;      // RR tool target line

   void Refresh(const string sym)
     {
      symbol    = sym;
      point     = SymbolInfoDouble(sym, SYMBOL_POINT);
      digits    = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      tickValue = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
      tickSize  = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
      lotStep   = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
      lotMin    = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
      lotMax    = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
     }

   // The ONE calculation everything depends on: money -> lots for a stop.
   // lots = riskMoney / (stopDistanceInTicks * tickValue)
   double LotForRisk(const double entry, const double stop, const double money) const
     {
      double dist = MathAbs(entry - stop);
      if(dist <= 0 || tickSize <= 0 || tickValue <= 0) return 0.0;
      double ticks = dist / tickSize;
      double raw   = money / (ticks * tickValue);
      // round down to lot step, clamp to broker limits
      double lots  = MathFloor(raw / lotStep) * lotStep;
      return MathMax(lotMin, MathMin(lotMax, lots));
     }
  };

#endif
