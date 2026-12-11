# Trade Evaluator — install and use

`TradeEvaluator.mq5` is a read-only Expert Advisor that turns MT5 account history
into chart trade reviews and a local performance dashboard. It never sends,
modifies, or closes an order.

## Included features

- Groups partial fills and partial exits into completed logical trades.
- Includes commission, swap, and fees in net P&L.
- Captures the first stop-loss for new trades and recovers it from historical
  orders when the broker retained it.
- Calculates initial money risk and realized R when a first SL is known.
- Draws a selected trade on its symbol chart with:
  - result stretch from entry to exit (green win, red loss, grey breakeven);
  - red entry-to-first-SL risk zone;
  - blue entry-to-initial-TP reward zone;
  - Entry, Exit, SL, and TP lines and labels.
- Provides Previous, Next, Draw Trade, and Clear controls in a compact MT5 panel.
- Exports completed trades every five seconds for the local browser dashboard.
- Dashboard filters: Today, This Week, This Month, Last 30 Days, All, custom
  dates, pair, and direction.
- Dashboard views: headline statistics, growth, balance drawdown, daily P&L
  calendar, pair performance, and trade ledger.

## Install the MT5 evaluator

1. In MT5 choose **File > Open Data Folder**.
2. Copy `src/Experts/TradeEvaluator.mq5` and `TradeEvaluator.ex5` to
   `MQL5/Experts/Battlestation/`.
3. Copy `src/Include/Battlestation/Agents/TradeEvaluator/` to
   `MQL5/Include/Battlestation/Agents/TradeEvaluator/` if recompiling.
4. In MT5 Navigator, right-click **Expert Advisors > Refresh**.
5. Drag **TradeEvaluator** onto one chart. It does not need Algo Trading
   permission because it is read-only.
6. Leave it attached so it can capture the original SL of future trades.

`InpHistoryDays` controls imported history; `0` requests everything the broker
still provides. The export is written to MT5's shared Common Files folder as:

```text
Battlestation/TradeEvaluator/trades.csv
```

## Review trades on the MT5 chart

The panel starts on the most recent completed trade.

1. Click **PREV** or **NEXT**. The selected trade is drawn automatically when its
   symbol matches the current chart.
2. If the panel says to open another symbol, open that symbol's chart and attach
   TradeEvaluator there, then select the trade and click **DRAW TRADE**.
3. Click **CLEAR** to remove evaluator drawings.
4. Click the header `-` to collapse the panel and `+` to restore it.

All objects use the `TE_` prefix. Removing the EA deletes only its own objects.

## Run the local dashboard

From the repository root:

```bash
python3 dashboard/server.py
```

Open `http://127.0.0.1:8765` in a browser. The server listens only on the local
computer and makes no cloud requests. It automatically finds the standard Wine
MT5 Common Files path used on this workstation.

For a different terminal or native Windows shared folder, pass the export path:

```bash
python3 dashboard/server.py --csv "/path/to/trades.csv"
```

The dashboard refreshes automatically every 30 seconds. **Refresh MT5 data**
reloads it immediately.

## How first SL and R are reported

- `captured`: the evaluator observed the SL as the position opened.
- `recovered`: the broker retained an SL on the historical opening order.
- `unknown`: no reliable original SL exists in MT5 history.

Realized R is `net P&L / initial money risk`. It is intentionally unavailable
when the first SL is unknown. Historical risk conversion is reconstructed using
MT5's symbol-aware `OrderCalcProfit`; prospective capture is the reliable path.

Keep the evaluator attached before opening trades if first-SL accuracy matters.

## Current limits

- The P&L curve is a completed-trade balance curve, not tick-by-tick floating
  equity.
- Deposits and withdrawals are excluded from trades; the first release does not
  yet display a cash-flow-adjusted account return percentage.
- Old trades cannot always reveal an SL that was added after entry.
- Chart review shows one selected completed trade at a time to keep MT5 fast and
  readable.
- MAE/MFE, tags, notes, screenshots, and session analysis remain later phases.

## Demo verification checklist

- Close one BUY and one SELL and confirm the panel total matches MT5 History.
- Test a partial close and confirm it appears once in the ledger.
- Open with an SL, move it, then close; verify the drawing keeps the first SL.
- Check win/loss colors on light and dark charts.
- Verify Previous/Next buttons release visually and Clear removes every drawing.
- Compare calendar daily net P&L with MT5, including commission and swap.
- Test week, month, custom date, pair, and direction filters.

This is an evaluation tool, not a guarantee of trading results. Always validate
analytics against the broker's account-history report.
