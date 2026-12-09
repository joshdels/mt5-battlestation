# Candle Scanner

`CandleScanner.mq5` is a separate, alert-only Expert Advisor. It does not place,
modify, or close trades. Attach it to a dedicated chart; keep `SimpleRiskPanel`
on a different chart because MT5 supports one EA per chart.

If only local chart markers are needed, use `src/Indicators/CandleMarkers.mq5`
instead. It has no checklist, alerts, or multi-chart discovery and can run on the
same chart as `SimpleRiskPanel` because it is a custom indicator, not an EA. It
shares the scanner's pin/doji geometry and default colors.

## What it does

- Discovers the exact symbol/timeframe combinations currently open as MT5 chart
  tabs and scans them on a timer, independent of chart ticks.
- Rebuilds the checklist automatically when a chart is opened, closed, or moved
  to another symbol or timeframe.
- Enables newly discovered chart combinations by default; click one to toggle it.
- Saves checklist choices and last-processed candles in terminal global variables.
- Evaluates only the most recently closed candle, never the forming candle.
- Sends one alert per newly processed pin bar without repeating it on every scan.
- Supports MT5 popup, sound, and optional mobile push notifications.
- Highlights historical pins on the attached chart: a blue/cyan line below the
  bullish pin and a yellow line over the bearish pin. Each line runs exactly
  from that candle's low to high instead of floating outside the candle.
- Marks non-pin doji (indecision) candles with a thin one-pixel orange
  low-to-high line. A valid pin takes priority: blue for buy/bullish and yellow
  for sell/bearish.

The default detector requires the rejection wick to be at least twice the candle
body and at least 60% of the full range. The opposite wick must be no more than
20% of the range, and the body must sit in the rejection end of the candle.
Wick geometry determines whether a candle is a pin/long-wick pattern. Its body
direction determines the marker color: bullish closes are blue and bearish
closes are yellow, even when the dominant wick points the other way.
Pins inside a recent range are ignored. A lower-wick pin must make a new low and
an upper-wick pin must make a new high versus the previous five candles. Change
this context window with `InpPinRangeLookback`.
These thresholds are EA inputs and can be adjusted before attaching the EA.
By default, a doji body may occupy no more than 10% of its full candle range;
adjust this with `InpMaxDojiBodyOfRange`.
`InpHighlightBars` controls how many closed candles are reviewed for chart
markers and now defaults to 750 candles. To set the reach in days instead, use
`InpHighlightDays`: any value above 0 overrides the bar count and converts that
many days into bars for the attached chart's timeframe (e.g. 30 days on M15 =
2880 bars, on H4 = 180 bars). Leave it at 0 to keep using `InpHighlightBars`.
Markers only appear where the terminal has already loaded that much history, so
scroll the chart left once if older candles are missing. Both inputs exist on the
`CandleScanner` EA and the `CandleMarkers` indicator. Markers follow the attached
chart's symbol and timeframe; the alert checklist continues scanning all enabled
combinations independently.

## Install

1. Copy `src/Experts/CandleScanner.mq5` into
   `MQL5/Experts/Battlestation/CandleScanner.mq5`.
2. Copy the repository's `src/Include/Battlestation` folder into
   `MQL5/Include/Battlestation`.
3. Compile the EA in MetaEditor and require `0 errors, 0 warnings`.
4. Attach it to one dedicated chart and leave MT5 running.
5. Open the symbol/timeframe chart tabs you want monitored. The board follows
   those tabs automatically; click an entry to disable or re-enable it.

The scanner reads exact broker symbol names directly from the open charts, so
suffixes such as `EURUSD.a` need no manual configuration. Duplicate tabs with
the same symbol and timeframe appear only once. The compact native-style panel
sits at the upper-left and pages long lists; `InpVisibleRows` controls its page
size, and `InpMaxOpenCharts` caps discovery work.

Use the `<` button at the left of the panel header to hide the settings. The
collapsed panel leaves only a small `>` restore button fixed at the upper-left.
This choice is saved and restored after MT5 restarts.

For mobile alerts, configure **Tools > Options > Notifications** in MT5 and then
enable `InpPushNotification`. Popup alerts are controlled by `InpPopupAlert` and
sound by `InpSoundAlert`.

## Startup behavior

MT5 must be open for an EA to scan. To resume scanning after starting the PC,
configure Windows to start MT5 automatically and keep a profile containing the
scanner chart. On its very first run, each cell records the latest closed candle
without alerting on historical data. On later starts, it can alert if the latest
closed candle is newer than the saved candle.

The scanner checks the newest closed candle after downtime; it does not replay a
long backlog of every candle that closed while MT5 was offline.

## Development guide

Before changing scanner detection, scheduling, persistence, alerts, or checklist
behavior, follow `.agents/candle-scanner-agent.md`. UI changes also use
`.agents/mt5-ui-agent.md`, and every source release uses
`.agents/build-verification-agent.md`.
