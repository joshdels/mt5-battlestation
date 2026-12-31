# News Markers

`NewsMarkers.mq5` is a chart-only indicator. It draws economic-calendar news
arrows for the chart symbol's currencies. It never trades and has no on-chart
panel — everything is set in the MT5 indicator **Inputs** tab.

It was split out of Session Markers so the Risk Panel's **NEWS** switch can turn
news on or off **independently of the session lines**. News Markers owns only
objects whose name starts with `NM_`, and on removal it deletes only those; your
drawings, positions, and chart settings are left alone.

## What it draws

A colored arrow sits at each economic-calendar event that matches the chart
symbol's currencies. Color shows importance: **red = high, orange = moderate,
silver = low**. The arrow points up from below a bullish candle and down from
above a bearish one; events past the last candle ride the current price.

**Click a news arrow to pop up its details** — event name, importance, time, and
the Actual / Forecast / Previous figures when the event carries them.

News arrows appear on **intraday charts only** (below Daily); at Daily and higher
they are hidden to avoid crowding.

## Inputs

- `InpNewsCurrencies` — comma list such as `USD,JPY`. Blank uses the chart
  symbol's own currencies (e.g. EURUSD → EUR and USD).
- `InpNewsMinImportance` — floor: Low-and-above, Moderate-and-above, or High-only.
- `InpNewsDaysBack` / `InpNewsDaysAhead` — the past/future window to draw (e.g. 7
  for a week of upcoming events).
- `InpNewsArrowSize` — arrow size (1–5).
- `InpNewsHighColor` / `InpNewsModerateColor` / `InpNewsLowColor` — per-importance
  colors.

## News requires the MT5 calendar

Arrows only appear when the terminal's economic calendar has data:

- Log in with a **MetaQuotes** demo or real account.
- Enable the calendar: **Tools > Options > Community** (allow news / calendar).

If no calendar data is available, the indicator prints a one-line hint to the
Experts log and draws no arrows.

## Install

1. Copy `src/Indicators/NewsMarkers.mq5` to
   `MQL5/Indicators/Battlestation/NewsMarkers.mq5`.
2. Compile it in MetaEditor and require `0 errors, 0 warnings`.
3. Attach **News Markers** from Navigator > Indicators to a chart, or use the
   **SimpleRiskPanel** Chart Tools **NEWS** switch to attach or remove it.

The indicator refreshes on each new candle and every few minutes, so upcoming
news stays current. It uses the chart's own symbol.
