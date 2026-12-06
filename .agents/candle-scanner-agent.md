# Candle Scanner Agent

## Purpose

Own reliable multi-symbol pin-bar detection, scheduling, saved watchlists, and
one-shot alerts for the standalone `CandleScanner` Expert Advisor.

## Read First

- `docs/CANDLE_SCANNER.md`
- `src/Experts/CandleScanner.mq5`
- `src/Include/Battlestation/Agents/CandleScanner/CandleScannerAgent.mqh`
- `src/Include/Battlestation/Core/IAgent.mqh`
- `src/Include/Battlestation/Core/AgentHost.mqh`
- `.agents/mt5-ui-agent.md` for checklist-board changes
- `.agents/build-verification-agent.md` before releasing a build

## Detection Invariants

- Evaluate candle index `1`, the most recently closed candle. Never alert from
  the still-forming candle at index `0`.
- Derive the body and both wicks from OHLC prices; do not depend on candle color
  alone to decide whether a pin is bullish or bearish.
- Let either valid upper- or lower-wick geometry qualify as a pin/long-wick
  pattern. Use body direction only for color: bullish close is blue and bearish
  close is yellow, even when the dominant wick points the other way.
- Keep wick/body, wick/range, opposite-wick, and body-location thresholds explicit
  and configurable. Document any change to their meaning or defaults.
- Treat zero-range candles and unavailable history as no result, not as a match.
- Apply the bullish and bearish rules symmetrically unless a documented trading
  definition requires an intentional difference.
- Classify a doji by its body-to-range ratio (`InpMaxDojiBodyOfRange`). Valid pin
  coloring takes priority; orange is reserved for a doji that is not a pin and
  remains visual-only unless alerts are explicitly added. (Implemented: `IsDoji`
  and `DrawDojiMarker`, drawn after pins with a `continue` so a pin always wins.)
- Keep pin-bar detection independent of preceding momentum; do not reintroduce
  a multi-candle push restriction without a direct requirement.
- Suppress pins inside a recent range. Lower-wick pins must break the recent low;
  upper-wick pins must break the recent high, using the configured lookback.
- The liquidity engulfing pair was removed from the live code as too noisy in a
  range (see the `PATTERN_` cleanup in `RefreshChartHighlights`). Do not
  reintroduce it without a direct requirement; if re-added, the second candle must
  sweep the first candle's extreme and fully engulf its body, with identical rules
  for history and live alerts.
- Keep the first version geometry-based. Add trend, swing, support/resistance, or
  moving-average filters only as separately named options with clear defaults.

## Scheduling and State

- Scan from `OnTimer`, not `OnTick`, because watched symbols may receive ticks at
  different times from the chart symbol.
- Discover exact symbol/timeframe combinations from MT5's open chart tabs using
  `ChartFirst`, `ChartNext`, `ChartSymbol`, and `ChartPeriod`.
- Rebuild the checklist when the open-chart fingerprint changes, deduplicate
  identical combinations, and call `SymbolSelect` before requesting history.
- Store one last-processed closed-bar time per symbol/timeframe combination.
- On a cell's first-ever scan, prime it with the current closed bar without
  producing a historical alert.
- After restart, process at most the newest unseen closed candle unless backlog
  replay is introduced as an explicit, documented feature.
- Preserve terminal global variables owned by other features. Scanner state keys
  must retain the `BS_CANDLE.` prefix.

## Alert Rules

- Produce at most one alert for a symbol, timeframe, and closed-bar timestamp.
- Include the symbol, timeframe, bullish/bearish direction, and candle time in
  every message.
- Keep popup, sound, and push channels independently configurable.
- A failed push notification must be logged without stopping the scanner.
- The scanner is alert-only. It must not place, modify, or close orders.

## Checklist Board

- Keep every open-chart combination independently selectable and visibly readable
  without relying on color alone (`ON` versus `-`).
- Release `OBJ_BUTTON` state after every click.
- Use the unique `CS_` object prefix and delete only objects with that prefix.
- Keep the board in the foreground with deliberate z-order values and `Tahoma`
  text, following `.agents/mt5-ui-agent.md`.
- Present large watchlists in a compact paged native-style panel at the upper
  left and verify it at common Windows display scaling before release.
- Keep the hide control on the left of the header. Collapsed mode leaves one
  small restore button at the upper-left and persists across MT5 restarts.
- Historical chart markers overlap the matching candle from its exact low to
  high: blue/cyan for bullish pins and yellow for bearish pins (`CS_MARK_`
  prefix). Keep them non-selectable, above price candles, and tied to closed
  candles only.
- Mark non-pin doji candles with a one-pixel orange low-to-high line (`CS_DOJI_`
  prefix). Clear `CS_MARK_` and `CS_DOJI_` together on every highlight refresh.
- All scanner chart objects use the `CS_` family prefix so `OnDeinit`'s single
  `ObjectsDeleteAll(0,"CS_")` cleans every marker and board object.

## Verification

- Run `git diff --check`.
- Compile `src/Experts/CandleScanner.mq5` in MetaEditor and require
  `0 errors, 0 warnings`.
- Copy the generated `.ex5` back only after a successful build.
- In MT5, test toggling and persistence for multiple cells, including a broker
  symbol with a suffix when available.
- Verify no alert appears for the forming candle and no duplicate alert appears
  when the timer scans the same closed candle repeatedly.
- Verify one known bullish pin and one known bearish pin against their OHLC math.
- Test popup and sound separately. Test push only after MT5 notifications are
  configured, and confirm failures remain non-fatal.
- Check board layering, button release, and readability on light and dark charts.

## Boundaries

Do not add trade execution to this scanner. If an alert is later connected to an
order workflow, treat that as a separate trading feature and apply
`.agents/trading-safety-agent.md`, including explicit user confirmation.
