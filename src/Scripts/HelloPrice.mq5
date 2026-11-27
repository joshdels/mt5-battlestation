//+------------------------------------------------------------------+
//| HelloPrice.mq5  -  your first MQL5 program                        |
//| A SCRIPT runs once from top to bottom, then stops.               |
//| OnStart() is where a script begins (like main() in other langs). |
//+------------------------------------------------------------------+

// This line tells MT5 "I am a script". Leave it.
#property script_show_inputs

void OnStart()
  {
   // _Symbol = the chart's symbol (e.g. "EURUSD"). It's a built-in variable.
   string symbol = _Symbol;

   // Ask the symbol for its current Bid and Ask price.
   double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);

   // Print() writes to the "Experts" tab at the bottom of MT5.
   Print("Hello! Symbol = ", symbol);
   Print("Bid = ", bid, "   Ask = ", ask);

   // Spread = how far apart buy/sell prices are, in points.
   long spread = SymbolInfoInteger(symbol, SYMBOL_SPREAD);
   Print("Spread = ", spread, " points");
  }
