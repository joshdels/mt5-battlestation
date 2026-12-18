# Candle Markers

`CandleMarkers.mq5` is a visual indicator for the chart where it is attached.
It reviews closed candles only; it does not place trades or send alerts.

## What the colors mean

- Blue: a bullish pin bar.
- Yellow: a bearish pin bar.
- Orange: a doji that was not already classified as a pin bar.

A pin bar needs a long rejection wick, a small opposite wick, and a new high or
low compared with recent candles. A doji has a small body relative to its full
range. These markers help you notice candles worth reviewing, but they are not
trade signals and do not predict the next move.

![Candle markers on USDJPY](images/candle-markers-usdjpy.png)

## Install

1. Copy `src/Indicators/CandleMarkers.mq5` to
   `MQL5/Indicators/Battlestation/CandleMarkers.mq5`.
2. Copy `src/Include/Battlestation` to `MQL5/Include/Battlestation`.
3. Compile the indicator in MetaEditor and require `0 errors, 0 warnings`.
4. Attach **CandleMarkers** from Navigator > Indicators to a chart.

If **SimpleRiskPanel** is on the chart, its **Chart Tools > CANDLES** switch can
attach or remove Candle Markers. Reattaching through that switch uses the
indicator's default inputs; use MT5's indicator properties for custom settings.

The indicator uses the current chart's symbol and timeframe. `InpHighlightBars`
sets how many closed candles are reviewed. Set `InpHighlightDays` above zero to
use a number of days instead. Older markers require that history to be loaded in
MT5.
