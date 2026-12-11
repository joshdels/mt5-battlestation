# Trade Evaluator — parked handoff

Status: **parked by user on 2026-12-11**

## Product decision

Keep the hybrid architecture, but present it to the user as one simple product:

1. `TradeEvaluator.ex5` runs inside MT5 to capture first-SL data and draw trades
   against real price candles.
2. `Battlestation Trade Evaluator.exe` is a standalone Windows desktop launcher
   for calendars, filters, graphs, statistics, and the trade ledger.

The dashboard must not require the user to install Python or enter terminal
commands. Build for Windows first because MT5 is a Windows application. The same
Windows executable should remain usable through Wine on the user's current Linux
workstation.

Do not attempt to place the complete analytics dashboard inside an MT5 chart.
MT5 remains the best surface for TradingView-style entry, exit, risk, reward,
first-SL, and initial-TP drawings. A desktop/browser surface remains the better
place for the P&L calendar and dense analytics.

## Implemented now

- Read-only `TradeEvaluator` EA and compiled EX5.
- Completed-trade history import and partial-fill grouping.
- Commission, swap, and fee-aware net P&L.
- Prospective first-SL capture with recovered/unknown confidence states.
- Initial-risk and realized-R calculations when the first SL is known.
- MT5 Previous/Next review panel.
- TradingView-style result, risk, reward, Entry, Exit, SL, and TP drawings.
- Local CSV export from MT5 Common Files.
- Local dashboard with date presets, custom dates, pair/direction filters, daily
  P&L calendar, growth, drawdown, pair performance, statistics, and ledger.
- MetaEditor verification: `0 errors, 0 warnings`.
- Dashboard API and syntax smoke tests.

Current implementation and usage are documented in `docs/TRADE_EVALUATOR.md`.
The broader design is in `docs/TRADE_EVALUATOR_PLAN.md`.

## Next implementation task

Package `dashboard/server.py`, `index.html`, `styles.css`, and `app.js` as a
standalone Windows executable named `Battlestation Trade Evaluator.exe`.

Acceptance criteria:

- Double-click starts the local dashboard and opens the default browser.
- No separately installed Python is required.
- Automatically discovers MT5 Common Files and `trades.csv`.
- If multiple MT5 installations are found, provides a simple account/source
  chooser and remembers the selection.
- Shows a friendly waiting screen when the evaluator has not exported data yet.
- Runs only on `127.0.0.1`; no cloud upload or external network dependency.
- Provides a clean shutdown action and prevents duplicate background instances.
- Works on native Windows and is smoke-tested under Wine on Linux.
- Includes version information and an uninstall/update path.
- Does not request MT5 credentials and has no order-execution capability.

Recommended packaging spike: evaluate PyInstaller `--onefile --windowed` first.
If startup time or antivirus false positives are unacceptable, compare a small
.NET launcher that hosts the static dashboard and reads the same CSV schema.
Choose based on the tested user experience, not framework preference.

## Manual verification still required

- Attach the EA in MT5 and compare totals against the broker History tab.
- Test BUY, SELL, partial closes, moved SL, and trades without an initial SL.
- Check chart drawings on both light and dark backgrounds.
- Confirm panel button release, collapse behavior, and cleanup.
- Confirm calendar day boundaries use the intended broker-server timezone.
- Test the packaged application on native Windows before calling it a release.

## Resume instruction

When the user says to resume, begin with the Windows packaging spike. Do not
redesign the collector or analytics unless a packaging test exposes a blocker.
Preserve unrelated working-tree changes, especially current Simple Risk Panel
work.
