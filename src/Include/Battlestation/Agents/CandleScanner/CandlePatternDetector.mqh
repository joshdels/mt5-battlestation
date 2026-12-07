//+------------------------------------------------------------------+
//| CandlePatternDetector.mqh                                        |
//| Shared, chart-independent pin-bar and doji geometry.             |
//+------------------------------------------------------------------+
#ifndef BS_CANDLEPATTERNDETECTOR_MQH
#define BS_CANDLEPATTERNDETECTOR_MQH

class CandlePatternDetector
  {
public:
   static int PinWickSide(const MqlRates &bar,
                          const double min_wick_body,
                          const double min_wick_range,
                          const double max_opposite_range)
     {
      double range=bar.high-bar.low;
      if(range<=0.0) return 0;
      double body=MathAbs(bar.close-bar.open);
      double safe_body=MathMax(body,range*0.02);
      double upper=bar.high-MathMax(bar.open,bar.close);
      double lower=MathMin(bar.open,bar.close)-bar.low;
      bool upper_pin=(upper>=safe_body*min_wick_body &&
                      upper/range>=min_wick_range &&
                      lower/range<=max_opposite_range &&
                      MathMax(bar.open,bar.close)<=bar.low+range*0.40);
      bool lower_pin=(lower>=safe_body*min_wick_body &&
                      lower/range>=min_wick_range &&
                      upper/range<=max_opposite_range &&
                      MathMin(bar.open,bar.close)>=bar.low+range*0.60);
      if(upper_pin && lower_pin) return (upper>=lower ? -1 : 1);
      if(lower_pin) return 1;
      if(upper_pin) return -1;
      return 0;
     }

   static double DominantWick(const MqlRates &bar,const int side)
     {
      if(side>0) return MathMin(bar.open,bar.close)-bar.low;
      if(side<0) return bar.high-MathMax(bar.open,bar.close);
      return 0.0;
     }

   static double RecentAvgRange(const MqlRates &rates[],const int index,
                                const int total,const int lookback)
     {
      double sum=0.0;
      int count=0;
      for(int i=index+1;i<total && count<lookback;i++,count++)
         sum+=(rates[i].high-rates[i].low);
      return (count>0 ? sum/count : 0.0);
     }

   static bool PinIsSignificant(const MqlRates &rates[],const int index,
                                const int total,const int lookback,
                                const double min_wick_factor,
                                const double min_wick_body,
                                const double min_wick_range,
                                const double max_opposite_range)
     {
      int side=PinWickSide(rates[index],min_wick_body,min_wick_range,
                           max_opposite_range);
      if(side==0) return false;
      double average=RecentAvgRange(rates,index,total,lookback);
      if(average<=0.0) return false;
      return DominantWick(rates[index],side)>=min_wick_factor*average;
     }

   static bool IsDoji(const MqlRates &bar,const double max_body_range)
     {
      double range=bar.high-bar.low;
      if(range<=0.0) return false;
      return MathAbs(bar.close-bar.open)/range<=max_body_range;
     }
  };

#endif
