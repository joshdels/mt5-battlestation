# Session Markers

`SessionMarkers.mq5` is a chart-only indicator. It draws vertical lines for
trading sessions, day/week boundaries, and economic-calendar news. It never
trades and has no on-chart panel — everything is set in the MT5 indicator
**Inputs** tab.

It only draws lines whose name starts with `SM_`, and on removal it deletes
only those. Your own drawings, positions, and chart settings are left alone.
Its labels and news arrows draw behind foreground panels such as the Simple Risk
Panel, while remaining visible on the open chart.

## Examples by timeframe

**M30:** violet-red Asia, blue London, and orange-red US session lines appear
alongside day/week separators. The orange arrows mark matching calendar news.

![Session Markers on an XAUUSD M30 demo chart](images/session-markers-m30.png)

**H4:** individual session-open lines are hidden to avoid crowding. Day and week
separators remain, and news arrows can still appear.

![Session Markers on an XAUUSD H4 demo chart](images/session-markers-h4.png)

**Daily:** week and month separators replace day lines. Session-open lines and
news arrows are hidden at this scale.

![Session Markers on an XAUUSD Daily demo chart](images/session-markers-d1.png)

These demo charts also contain other drawings and indicators. Session Markers
owns the session/split lines and calendar news arrows, not the moving averages,
shaded price areas, or trade levels visible in the screenshots.

## What it draws

- **Sessions** — a solid vertical line at each session's open, labelled
  `Asia`, `London`, `US` (optionally close lines too):
  - Asia (Tokyo): violet-red
  - London: blue
  - US (New York): orange-red
  Session hours are entered in **GMT**. Set `InpServerGmtOffset` to your
  broker's server offset from GMT so the lines land at the right place on the
  chart. Lines are solid and labelled by default; change color, thickness
  (`InpSessionWidth`), and style per taste. Sessions draw on **H1 and lower**
  only; on H4 and above they would crowd the chart, so they are hidden there.
- **Day / Week / Month** — these adapt to the chart timeframe so the chart never
  gets clunky:
  - Below Daily (incl. H4): **day** separators (labelled `Mon`, `Tue`, …) plus
    **week** separators (each Monday).
  - Daily and higher: **week** plus **month** separators (labelled `Jan`,
    `Feb`, …) — day lines are dropped.
  Each level has its own color, width, style, and look-back count.
- **News** — a colored arrow sits above the candle at each economic-calendar
  event that matches the chart symbol's currencies. Color shows importance:
  red = high, orange = moderate, silver = low. **Click a news arrow to pop up
  its details** (event name, importance, time). Set the window with
  `InpNewsDaysBack` and `InpNewsDaysAhead` (e.g. 7 for a week of upcoming
  events), the floor with `InpNewsMinImportance`, and the arrow size with
  `InpNewsArrowSize`. Upcoming events (past the last candle) ride the current
  price. News arrows appear on intraday charts only; Daily and higher hide them.

By default news currencies are taken from the chart symbol (e.g. EURUSD → EUR
and USD). Override with `InpNewsCurrencies`, a comma list such as `USD,JPY`.

## News requires the MT5 calendar

News lines only appear when the terminal's economic calendar has data:

- Log in with a **MetaQuotes** demo or real account.
- Enable the calendar: **Tools > Options > Community** (allow news / calendar).

If no calendar data is available, the indicator prints a one-line hint to the
Experts log and simply draws no news lines; sessions and splits still work.

## Install

1. Copy `src/Indicators/SessionMarkers.mq5` to
   `MQL5/Indicators/Battlestation/SessionMarkers.mq5`.
2. Compile it in MetaEditor and require `0 errors, 0 warnings`.
3. Attach **Session Markers** from Navigator > Indicators to a chart.

If **SimpleRiskPanel** is on the chart, its **Chart Tools > SESSIONS** switch can
attach or remove Session Markers. Reattaching through that switch uses the
indicator's default inputs, including the server GMT offset. Set custom values
in MT5's indicator properties if needed.

The indicator refreshes on each new candle and every few minutes, so upcoming
sessions and news stay current. It uses the chart's own symbol.
