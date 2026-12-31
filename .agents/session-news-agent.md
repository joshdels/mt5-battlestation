# Session & News Agent

## Purpose

Own the two chart-only market-structure indicators: **Session Markers**
(`SessionMarkers.mq5`) for session-open and day/week/month lines, and **News
Markers** (`NewsMarkers.mq5`) for economic-calendar arrows. They are separate
indicators on purpose, so the Risk Panel can toggle each independently.

## Read first

- `src/Indicators/SessionMarkers.mq5`
- `src/Indicators/NewsMarkers.mq5`
- `docs/SESSION_MARKERS.md` and `docs/NEWS_MARKERS.md`
- The CANDLES/SESSIONS/NEWS switches in `src/Experts/SimpleRiskPanel.mq5`

## Why they are split

News used to be drawn by Session Markers, which meant the NEWS switch did nothing
unless SESSIONS was attached. Splitting news into its own indicator makes each
switch attach/remove its own indicator through the same `ToggleIndicator` path as
CANDLES — no shared global variables, no custom events, and the button state is
simply `IndicatorAttached(name)`. Do not re-merge them or reintroduce a
cross-indicator coupling to "save a file"; independence is the feature.

## Checklist

- Each indicator draws only objects under its own prefix — `SM_` for Session
  Markers, `NM_` for News Markers — and on removal deletes only those. Never
  touch the user's drawings, positions, or chart settings.
- Keep session hours in **GMT** and convert with `InpServerGmtOffset`; a broker
  offset change must shift every session line consistently.
- Respect timeframe gates: sessions on H1 and below, day+week below Daily,
  week+month at Daily and above (Session Markers); news arrows intraday only,
  `< PERIOD_D1` (News Markers).
- News Markers owns the calendar logic: currency resolution from the symbol or
  `InpNewsCurrencies`, importance filter, and the clickable arrow that alerts the
  event details. Treat a missing calendar as a normal state — print the one-line
  hint and draw nothing.
- The short names the panel matches on are exact: `Session Markers` and
  `News Markers` (set via `IndicatorSetString(INDICATOR_SHORTNAME, ...)`). If you
  change one, update `SESSION_NAME` / `NEWS_NAME` in the panel in the same commit.

## Boundaries

Neither indicator trades or draws a panel. Keep sessions and news independent of
each other and of the Risk Panel's own objects. Coordinate dock layout and switch
appearance with the mt5-ui-agent playbook.
