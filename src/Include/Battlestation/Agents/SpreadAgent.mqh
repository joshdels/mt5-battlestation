//+------------------------------------------------------------------+
//| SpreadAgent.mqh  -  WORKED EXAMPLE (fully functional starter)    |
//| Draws current spread (in points) as a label in the corner.       |
//| Study this one first - it shows the full agent shape end to end. |
//+------------------------------------------------------------------+
#ifndef BS_SPREADAGENT_MQH
#define BS_SPREADAGENT_MQH

#include "../Core/IAgent.mqh"

class SpreadAgent : public IAgent
  {
private:
   string            m_label;
public:
   string Name() const override { return "SpreadAgent"; }

   bool OnInit(Context *ctx) override
     {
      m_label = Name() + "_lbl";
      ObjectCreate(0, m_label, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, m_label, OBJPROP_CORNER, CORNER_RIGHT_UPPER);
      ObjectSetInteger(0, m_label, OBJPROP_XDISTANCE, 10);
      ObjectSetInteger(0, m_label, OBJPROP_YDISTANCE, 20);
      ObjectSetInteger(0, m_label, OBJPROP_ANCHOR, ANCHOR_RIGHT_UPPER);
      return true;
     }

   void OnTick(Context *ctx) override
     {
      long spread = SymbolInfoInteger(ctx.symbol, SYMBOL_SPREAD); // in points
      color c = (spread <= 15) ? clrLime : (spread <= 40 ? clrOrange : clrRed);
      ObjectSetString (0, m_label, OBJPROP_TEXT, StringFormat("Spread: %d pts", spread));
      ObjectSetInteger(0, m_label, OBJPROP_COLOR, c);
     }

   void OnChartEvt(Context *ctx, const int id, const long &lp,
                   const double &dp, const string &sp) override { }

   void OnDeinit(Context *ctx) override { ObjectDelete(0, m_label); }
  };

#endif
