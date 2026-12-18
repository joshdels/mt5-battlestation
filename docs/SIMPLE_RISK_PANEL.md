# Simple Risk Panel — install, use, and study

`SimpleRiskPanel.mq5` is an **Expert Advisor (EA)**. It must be an EA because it
needs to stay alive, react to mouse drags, read the trading account, and place
market or pending orders. A script runs only once; an indicator should not be
used for trade execution.

> Start on an MT5 demo account. This is learning software, not a guarantee of
> loss limits. Gaps, slippage, commissions, swaps, broker rules, and incorrect
> inputs can make the real result differ from the estimate.

## What it does

- Detects the chart symbol and the account balance or equity.
- Lets you risk either a percentage or a fixed amount in the account currency.
- Calculates lot size automatically from Entry → Stop Loss using MT5's own
  `OrderCalcProfit`, then rounds **down** to the broker's lot step.
- Refuses to force the broker minimum lot when that would exceed the chosen risk.
- Draws draggable Entry, Stop, and Target lines and shows the live R multiple.
- The target-mode switch above ENTER TRADE uses the selected R:R Take
  Profit, or choose **NO TP | UNCAPPED** to send the order without a broker TP.
- Labels the chart lines as `ENTRY 0R`, `SL -1R`, and live `TP +xR` so the
  reward multiple remains visible while adjusting the plan.
- Supports Market, Limit, and Stop orders for both Buy and Sell.
- Requires two clicks to trade: **ENTER TRADE**, then **CLICK AGAIN TO ENTER**.
- Plays MT5's native successful-operation sound after an order is accepted.
- Shows the current spread in native dark text, turning red only when high.
- Shows candle time remaining for the current chart timeframe.
- Shows total planned SL risk across open positions in money and as a percentage
  of balance/equity, and counts positions that have no SL.
- Enforces a **daily new-trade limit** (`InpMaxTradesPerDay`, default 5). Once the
  cap is reached the panel refuses to arm or send any new market or pending order
  — from both the auto-sized and manually dragged workflows — while still letting
  you manage or close positions already open. The `X/Y today` count is shown on
  the ACCOUNT & MARKET row, and the counter resets at the start of each server
  trading day. Set `InpMaxTradesPerDay` to `0` to disable the limit.
- Lets you hover and select a candle to place SL beyond its low/high plus the
  current spread; TP then moves automatically to the selected R:R.
- With `InpSpreadComp` on (default), the spread is treated as a cost, not reward:
  **1R is measured to the raw wick** (spread excluded), the stop sits one live
  spread beyond the wick, and the target is `1R × R:R + one spread` so a 3R plan
  still nets about 3R after paying the spread. This also applies when dragging.
  Because 1R is the raw wick, the lot is sized on the raw distance, so the real
  loss if stopped is slightly above the planned risk; the panel's estimated-loss
  figure shows that true (padded-stop) amount. Turn `InpSpreadComp` off to size
  and target on the full padded stop with no spread added to the target.
- Collapses to a small header with the `-` button and expands downward with `+`.
- Hides and locks the Entry, Stop Loss, and Take Profit drawings while collapsed,
  then restores the same trade plan when expanded.
- Follows the current chart symbol/timeframe and restores panel preferences when
  that chart window changes market or timeframe.

The fixed-money option is called “money,” not “dollars,” because an account may
use USD, PHP, EUR, or another deposit currency. MT5 performs the conversion.

## Install it in MT5

1. In MT5, choose **File → Open Data Folder**.
2. Open `MQL5`, then `Experts`.
3. Copy `src/Experts/SimpleRiskPanel.mq5` into `MQL5/Experts/Battlestation`.
4. Copy `src/Include/Battlestation/Agents/RiskManagement` into
   `MQL5/Include/Battlestation/Agents/RiskManagement`.
5. In MT5 press **F4** to open MetaEditor.
6. In MetaEditor's Navigator, find
   `Experts/Battlestation/SimpleRiskPanel.mq5`, open it, and
   press **F7** (Compile). The bottom should show `0 errors`.
7. Return to MT5. In Navigator, right-click **Expert Advisors → Refresh**.
8. Open the symbol chart you want, then drag **SimpleRiskPanel** onto it.
9. Tick **Allow Algo Trading**, click OK, and turn on MT5's main **Algo Trading**
   button. Test on a demo account first.

The EA includes
`src/Include/Battlestation/Agents/RiskManagement/RiskManagementAgent.mqh`.
When copying manually, keep that file under the same `MQL5/Include/Battlestation/`
path. Alternatively, copy this repository's `src/Include/Battlestation` folder
into MT5's `MQL5/Include` folder before compiling.

If the panel says “Enable Algo Trading,” both the EA permission and MT5's main
Algo Trading switch must be enabled.

## Use it

1. Click **BUY/SELL** to choose direction.
2. Click **MARKET/LIMIT/STOP** to cycle the order type.
3. Click **RISK %/RISK MONEY**, then type a positive number in the white Risk box.
4. Drag the red Stop line. For a Buy it must be below Entry; for a Sell it must
   be above Entry.
5. Or click **PICK SL**, hover a candle until it is outlined, then click it. For
   BUY the stop goes below its low; for SELL it goes above its high. One current
   spread is added as a buffer and Target moves to the selected R:R (with
   `InpSpreadComp` on, 1R is the raw wick and Target also clears one spread).
6. Drag Target, or type `2` in Target R:R to place it at 2R.
   Use the TP button beside RESET to switch between that fixed R:R target and an
   uncapped order with no Take Profit. Switching modes always disarms the order.
   In uncapped mode the R:R field disappears and target calculations stop. Lot
   size and estimated loss still use your stop. Switching TP back on restores
   the R:R field and places the target using the selected ratio.
7. For a pending order, drag Entry to a broker-valid side of current price:
   - Buy Limit below Ask; Sell Limit above Bid.
   - Buy Stop above Ask; Sell Stop below Bid.
8. Read the calculated lot and estimated risk. Click **ENTER TRADE** once, verify
   everything, then click the dark confirmation button again to send it.

For Market mode, Entry follows the live Ask for buys or Bid for sells and cannot
be dragged. Limit and Stop modes unlock the Entry line.

The market row includes the current timeframe countdown, for example
`EURUSD M15 | 00:08:31 | 12 pt`. It uses the broker's trade-server clock.

## Moving between charts and symbols

The panel always reads MT5's current `_Symbol` and `_Period`. If you change the
symbol or timeframe in the same chart window, MT5 reloads the EA. Panel settings
and the Entry, Stop, and Target plan are restored using terminal global variables.
Price plans are keyed by chart, symbol, and timeframe, so EURUSD prices are never
reused on XAUUSD. Unsafe stale geometry is reset automatically.

MT5 EAs belong to chart windows, so one EA cannot visually jump between several
open windows. To have the panel everywhere, attach it to each chart or save a
chart template containing the EA and apply that template to your charts.

For chart-only pin and doji drawings alongside this EA, attach the
`CandleMarkers` custom indicator. MT5 permits indicators and one EA on the same
chart.

### Apply the panel template to every open chart

1. Configure one chart with `SimpleRiskPanel` and the indicators you want.
2. Right-click that chart and choose **Template → Save Template**. Save it as
   `BattlestationRiskPanel.tpl`.
3. Install and compile
   `src/Scripts/ApplyPanelTemplateToAllCharts.mq5` under `MQL5/Scripts`.
4. Run the script once from Navigator → Scripts.
5. Confirm the warning. The script applies the template to all open charts and
   processes its own chart last.

Applying a template replaces every target chart's current appearance,
indicators, and EA settings. It does not close positions or pending orders.

## The central formula

Conceptually:

```text
risk money = balance × risk percent / 100
lot size   = risk money / expected loss for one lot from Entry to Stop
```

The code asks MT5 for the second value with `OrderCalcProfit`. That handles gold,
forex, indices, different quote currencies, and unusual contract sizes more
reliably than assuming every symbol has the same pip value.

Example: a USD account has a $10,000 balance and uses 1% risk. Risk money is
$100. If MT5 calculates that Entry → Stop would lose $250 for 1.00 lot, the raw
size is `100 / 250 = 0.40` lot. The EA rounds down to the broker's lot step.

## Study map

Read `SimpleRiskPanel.mq5` in this order:

1. Inputs and state — what the user can change and what the EA remembers.
2. `MakeLabel`, `MakeButton`, `MakeEdit`, `MakeLine` — chart UI building blocks.
3. `RiskMoney`, `LossForOneLot`, `CalculateLots` — automatic position sizing.
4. `GeometryIsValid` — protects against upside-down lines and invalid pending
   order placement.
5. `ExecuteOrder` — the single function allowed to send an order.
6. `OnInit`, `OnTick`, `OnTimer`, `OnChartEvent` — the MT5 event lifecycle.

## Known limits

- One panel per chart and one trade plan per chart.
- No partial take profits, break-even, trailing stop, or portfolio-wide risk.
- Commission is not included in the lot calculation.
- The panel validates direction and common pending-order rules, but the broker
  remains the final authority on minimum stop distance, filling, and trading hours.
- Each chart/symbol/timeframe keeps its own saved price plan. Unsafe stale plans
  reset instead of being restored.
- The daily trade limit counts only orders this panel sends, per chart window; it
  does not count trades placed by hand in MT5 or by other EAs, and the day rolls
  over on the broker/server clock, not your PC clock.

Those limits keep version 1 readable. Add features only after the demo workflow
is comfortable and the current file makes sense.
