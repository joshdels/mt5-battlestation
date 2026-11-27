//+------------------------------------------------------------------+
//| PatternAgent.mqh  -  STARTER STUB (candlestick highlighter)      |
//|                                                                  |
//| Job: scan recent candles, detect patterns, draw an arrow/label   |
//| on matches. Start with ONE pattern (bullish engulfing) and copy  |
//| the shape for the rest. Keep each detector a tiny pure function. |
//+------------------------------------------------------------------+
#ifndef BS_PATTERNAGENT_MQH
#define BS_PATTERNAGENT_MQH

#include "../Core/IAgent.mqh"

class PatternAgent : public IAgent
  {
private:
   datetime          m_lastBar;     // only scan on a NEW closed bar

   // --- pure detectors: take OHLC of two bars, return true on match ---
   // prev = older candle (index i+1), cur = newer candle (index i)
   bool IsBullEngulf(const double po,const double pc,
                     const double o,const double c) const
     {
      return (pc < po)            // prev red
          && (c  > o)             // cur green
          && (c  >= po)           // cur close engulfs prev open
          && (o  <= pc);          // cur open engulfs prev close
     }
   // TODO: IsBearEngulf, IsHammer, IsDoji, IsShootingStar ... same shape.

   void Mark(const string tag, const datetime t, const double price, const bool bull)
     {
      string name = Name() + "_" + tag + "_" + (string)t;
      ObjectCreate(0, name, OBJ_ARROW, 0, t, price);
      ObjectSetInteger(0, name, OBJPROP_ARROWCODE, bull ? 233 : 234); // up/down
      ObjectSetInteger(0, name, OBJPROP_COLOR, bull ? clrLime : clrRed);
     }

public:
   string Name() const override { return "PatternAgent"; }

   bool OnInit(Context *ctx) override { m_lastBar = 0; return true; }

   void OnTick(Context *ctx) override
     {
      datetime bt = (datetime)iTime(ctx.symbol, _Period, 0);
      if(bt == m_lastBar) return;            // same bar, skip
      m_lastBar = bt;

      // index 1 = last CLOSED candle, 2 = the one before it
      double po = iOpen (ctx.symbol,_Period,2), pc = iClose(ctx.symbol,_Period,2);
      double o  = iOpen (ctx.symbol,_Period,1), c  = iClose(ctx.symbol,_Period,1);
      double lo = iLow  (ctx.symbol,_Period,1);

      if(IsBullEngulf(po,pc,o,c))
         Mark("bullEng", (datetime)iTime(ctx.symbol,_Period,1), lo, true);
      // TODO: call the other detectors here.
     }

   void OnChartEvt(Context *ctx,const int id,const long &lp,
                   const double &dp,const string &sp) override { }

   void OnDeinit(Context *ctx) override
     {
      // delete everything we prefixed with our name
      ObjectsDeleteAll(0, Name() + "_");
     }
  };

#endif
