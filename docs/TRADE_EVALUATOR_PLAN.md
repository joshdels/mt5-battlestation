# Trade Evaluator — product and execution plan

Status: **initial local release implemented; parked pending Windows EXE packaging**

Decision handoff: see `docs/TRADE_EVALUATOR_HANDOFF.md`.

## Goal

The Trade Evaluator is the third Battlestation tool: a read-only trading journal
and performance analyzer inspired by Myfxbook and TradeZella, while keeping all
account data local by default.

It should answer three questions clearly:

1. What happened on each trade?
2. Which days, symbols, directions, and setups are helping or hurting?
3. Is the account growing with acceptable risk and drawdown?

It must not place, modify, or close orders. The existing Simple Risk Panel remains
the only trading tool.

## Recommended product shape

Use a **hybrid design**, not one oversized MT5 panel:

- **Trade Evaluator EA in MT5:** reads trade events and account history, records
  durable trade facts, and draws selected historical trades on the chart.
- **Local browser dashboard:** provides the calendar, filters, charts, tables,
  statistics, and responsive layout. It runs on the user's computer and reads
  exported evaluator data; cloud upload is not required.

MT5 chart objects are well suited to Entry/SL/TP drawings. A browser is much
better for calendars, dense tables, tooltips, range filters, and multiple graphs.
Keeping the collector and dashboard separate also lets analytics change without
touching order execution.

## Experience design

### MT5 chart review

Attach `TradeEvaluator` to one chart and choose a date range or a trade from a
compact review panel. For trades matching the current chart symbol, draw:

- a green translucent rectangle from entry to exit for a winning trade;
- a red translucent rectangle from entry to exit for a losing trade;
- a neutral grey rectangle for breakeven;
- an entry marker and an exit marker;
- the **first recorded stop-loss** as a red segment;
- the initial take-profit as a blue segment when known;
- a label with side, volume, net P&L, R result, and duration.

The rectangle stretches horizontally from first entry time to final exit time and
vertically across the trade's entry/exit price range. BUY and SELL remain
understandable from marker text and direction, not color alone. Drawings use a
dedicated `TE_` prefix, remain behind panels, and cleanup removes only `TE_`
objects.

Chart controls should include Previous/Next trade, Show/Hide trades, Winners /
Losers / All, and Open Dashboard. Complex filtering belongs in the browser.

### Local browser dashboard

The default landing page is an Overview with a shared filter bar:

- preset ranges: Today, This Week, This Month, Last 30 Days, Year to Date, All;
- custom start/end dates;
- symbol, direction, result, account, magic number, and manual/EA source;
- later: session, setup/tag, and notes.

Every card and chart responds to the same filter. The selected range and timezone
must always be visible.

Dashboard pages:

1. **Overview** — net P&L, return %, win rate, profit factor, expectancy, average
   R, trade count, average win/loss, largest win/loss, and max drawdown.
2. **P&L Calendar** — month/week calendar whose cells show daily net P&L, return
   %, trades, and win/loss count. Green/red intensity reflects magnitude; text
   carries the exact value.
3. **Equity and Growth** — cumulative net P&L, balance curve, drawdown curve, and
   account growth percentage, filterable by day and range.
4. **Symbols** — net P&L and R by pair, win rate, profit factor, trade count, and
   contribution chart. Clicking a symbol filters the full dashboard.
5. **Trades** — sortable trade ledger with expandable detail and a button to
   focus that trade in MT5 in a later phase.
6. **Statistics** — streaks, holding time, long versus short, day of week, hour or
   session, costs, and risk consistency.

Use restrained colors and accessible labels. Profit should be green, loss red,
drawdown orange/red, and neutral data grey/blue. Charts need tooltips and exact
values; color must never be the only carrier of meaning.

## Definitions that must be fixed before coding

Analytics becomes misleading when terms are vague. Version 1 should use these
definitions:

- **Trade:** one logical position lifecycle for account + symbol + position ID,
  from first entry deal to final exit. Partial entries and exits are grouped.
- **Gross P&L:** sum of exit-deal trading profit.
- **Net P&L:** profit + commission + swap + fee for all deals assigned to the
  trade. Calendar and headline statistics use net P&L.
- **Win/loss/breakeven:** based on net P&L after a small account-currency epsilon.
- **Return %:** daily net P&L divided by start-of-day balance, excluding deposits
  and withdrawals. Overall growth should separate trading P&L from cash flows.
- **Initial risk:** money loss from weighted entry to the first known SL, using
  symbol-aware MT5 calculation and actual opening volume. If no first SL is known,
  R-based metrics are unavailable for that trade.
- **Realized R:** net P&L divided by initial risk. Mark it unavailable rather than
  treating missing risk as zero.
- **Trading day:** broker server time initially. A configurable display timezone
  may be added, but the chosen timezone must be displayed everywhere.
- **Drawdown:** peak-to-trough decline on the reconstructed balance curve. Label
  it as balance drawdown until floating-equity snapshots are recorded.

Both MT5 netting and hedging accounts must be tested. Never assume one entry and
one exit deal per trade.

## First stop-loss feasibility

This is possible reliably **from the moment the evaluator is installed**:

- listen to `OnTradeTransaction`;
- when a position first opens, store its entry, side, volume, SL, TP, order,
  deal, position ID, magic number, comment, and server timestamp;
- preserve `first_sl` permanently even if the live SL later moves;
- record later SL changes separately as an optional stop-history timeline.

For older history, MT5 may expose an SL on the original historical order, but it
does not guarantee enough information to reconstruct every first SL, especially
when the SL was added or changed after entry. Historical import therefore uses a
confidence flag:

- `captured` — observed live by the evaluator;
- `recovered` — read from the original historical order;
- `unknown` — unavailable; no fabricated line or R value.

The Simple Risk Panel can later publish its planned raw stop, broker stop, target,
and planned risk under the shared position/order identifiers. That optional
integration would make evaluator data richer without giving the evaluator any
trading authority.

## Data and architecture

Keep three layers with explicit boundaries:

```text
MT5 account history + live trade events
                |
       Trade Evaluator EA (read only)
                |
     versioned local export/snapshot
          /                 \
 MT5 chart drawings     browser dashboard
```

### Collector

Create a standalone `src/Experts/TradeEvaluator.mq5`. It should use timer/event
work rather than expensive `OnTick` scanning. Reusable code belongs under
`src/Include/Battlestation/Agents/TradeEvaluator/`.

Responsibilities:

- import orders and deals incrementally with `HistorySelect`;
- capture live position/SL events;
- normalize partial fills and closes into logical trades;
- deduplicate by stable account, order, deal, and position identifiers;
- persist a schema version and last successful sync checkpoint;
- export through a temporary file followed by rename so the dashboard never
  reads a half-written snapshot;
- rebuild safely from broker history while preserving captured first-SL records.

Prefer MT5's Common Files area for a versioned JSON or CSV interchange file and
a separate durable evaluator store. Secrets and terminal-local absolute paths do
not belong in the repository. The exact storage format should be proven with a
small spike before the full dashboard is built.

### Dashboard

Build a local application under a separate `dashboard/` directory. A small local
web server reads the snapshot and performs filters/aggregations. It binds only to
`127.0.0.1` by default and makes no network requests unless the user explicitly
enables a future integration.

The browser must not connect to MT5 trading functions. Treat imported fields as
untrusted input, escape displayed comments, validate the schema version, and
show last-sync time plus stale/error states.

## Delivery phases

### Phase 0 — definitions and data spike

- Confirm the definitions above using demo-account examples.
- Export a small sample covering BUY, SELL, partial close, commission, swap,
  deposit, manual trade, and Risk Panel trade.
- Verify which order/deal fields the broker retains for initial SL and position
  identifiers on both hedging and netting accounts.
- Choose and document the interchange/storage format.

Exit: a fixture file and expected totals that can be checked by hand.

### Phase 1 — trustworthy journal core

- Implement incremental history import and live first-SL capture.
- Produce the normalized trade ledger and daily aggregates.
- Add deterministic tests around grouping, costs, cash flows, duplicates, and
  missing SL.
- Show a basic read-only trades table and summary totals.

Exit: ledger totals reconcile to MT5 history for the selected range.

### Phase 2 — MT5 trade drawings

- Draw winning, losing, and breakeven trade spans on the current symbol.
- Draw entry, exit, first SL, and initial TP when known.
- Add compact native review controls and capped/paged object creation so long
  histories do not freeze the chart.

Exit: BUY/SELL, partial-close, overlapping-trade, light/dark chart, and cleanup
checks pass in MT5.

### Phase 3 — performance dashboard

- Add shared range/symbol filters, overview cards, daily P&L calendar, equity and
  drawdown charts, symbol graph, and ledger drill-down.
- Add CSV export of the currently filtered view.
- Reconcile every visual total to the Phase 1 fixtures.

Exit: weekly, monthly, custom-range, and per-pair totals match the ledger.

### Phase 4 — advanced analytics and journal context

- Add R-multiple analysis, stop-change timeline, MAE/MFE where price-history
  quality permits, sessions, tags, screenshots, notes, and setup performance.
- Integrate planned-risk metadata from Simple Risk Panel.
- Add backup/restore and optional read-only multi-account comparison.

MAE/MFE must state whether it is reconstructed from bars or ticks; bar-based
values are estimates, not exact execution paths.

## Version 1 scope

Ship these first:

- automatic account-history import;
- prospective first-SL capture plus confidence indicator;
- completed-trade drawings on the MT5 chart;
- daily P&L calendar;
- week/month/custom filters;
- pair performance chart and table;
- balance growth, cumulative P&L, and balance drawdown;
- core statistics and a searchable trade ledger;
- local-only operation and CSV export.

Defer cloud sync, broker login, social sharing, AI coaching, screenshots, manual
tagging, exact tick-based MAE/MFE, and mobile hosting. Those features add privacy,
security, or data-quality work without improving the trustworthy core.

## Verification plan

- Run `git diff --check` for every change.
- Compile the evaluator EA in MetaEditor and require `0 errors, 0 warnings`.
- Reconcile imported deal, commission, swap, fee, and net totals against MT5's
  account-history report.
- Test duplicate imports and restart recovery.
- Test BUY/SELL, partial entry, partial close, multiple positions on one symbol,
  netting, hedging, missing SL, moved SL, TP close, SL close, manual close, and
  broker rejection on a demo account.
- Verify drawings are behind panels, remain readable on light/dark charts, and
  delete only `TE_` objects.
- Test dashboard presets at broker-week/month boundaries and custom inclusive
  date ranges.
- Check that deposits and withdrawals do not appear as trading profit.
- Confirm the dashboard works offline and listens only on localhost.

## Recommended next action

Start with Phase 0, not the polished dashboard. Record five to ten controlled
demo trades that exercise partial closes and SL changes, then create a normalized
fixture and reconciliation sheet. Once the numbers are trustworthy, implement
the collector before the chart drawings, and build the browser UI on top of the
same ledger.
