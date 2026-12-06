//+------------------------------------------------------------------+
//| RiskManagementAgent.mqh                                         |
//| Shared helpers for the risk-management panel.                   |
//|                                                                  |
//| This folder is the home for risk-management agent code. The EA  |
//| remains a small, installable entry point while reusable market  |
//| and persistence logic lives here.                               |
//+------------------------------------------------------------------+
#ifndef BS_RISK_MANAGEMENT_AGENT_MQH
#define BS_RISK_MANAGEMENT_AGENT_MQH

class RiskManagementAgent
  {
public:
   // Return seconds until the current candle for `period` closes.
   // SeriesInfoInteger uses broker/server time, which keeps the countdown
   // aligned with the candles displayed by MT5 rather than the PC clock.
   static long CandleSecondsLeft(const string symbol,const ENUM_TIMEFRAMES period)
     {
      datetime open_time=(datetime)SeriesInfoInteger(symbol,period,SERIES_LASTBAR_DATE);
      int seconds=PeriodSeconds(period);
      if(open_time<=0 || seconds<=0) return -1;
      long left=(long)(open_time+seconds-TimeTradeServer());
      return MathMax(0,left);
     }

   static string Duration(const long total_seconds)
     {
      if(total_seconds<0) return "--:--";
      long days=total_seconds/86400;
      long hours=(total_seconds%86400)/3600;
      long minutes=(total_seconds%3600)/60;
      long seconds=total_seconds%60;
      if(days>0) return StringFormat("%dd %02d:%02d",days,hours,minutes);
      return StringFormat("%02d:%02d:%02d",hours,minutes,seconds);
     }

   static string TimeframeName(const ENUM_TIMEFRAMES period)
     {
      string name=EnumToString(period);
      StringReplace(name,"PERIOD_","");
      return name;
     }

   static string Clock(const string symbol,const ENUM_TIMEFRAMES period)
     {
      return TimeframeName(period)+" "+Duration(CandleSecondsLeft(symbol,period));
     }

   // ChartID stays stable when the user changes the symbol or timeframe in
   // the same chart window, so it is a useful key for panel preferences.
   static string StateKey(const string field)
     {
      return "BS.RiskPanel."+IntegerToString(ChartID())+"."+field;
     }

   static void SaveNumber(const string field,const double value)
     {
      GlobalVariableSet(StateKey(field),value);
     }

   static double LoadNumber(const string field,const double fallback)
     {
      string key=StateKey(field);
      return GlobalVariableCheck(key) ? GlobalVariableGet(key) : fallback;
     }
  };

#endif
