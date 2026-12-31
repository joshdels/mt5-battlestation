# Simple Risk Panel — install, use, and study

`SimpleRiskPanel.mq5` is an **Expert Advisor (EA)**. It must be an EA because it
needs to stay alive, react to mouse drags, read the trading account, and place
market or pending orders. A script runs only once; an indicator should not be
used for trade execution.

> Start on an MT5 demo account. This is learning software, not a guarantee of
> loss limits. Gaps, slippage, commissions, swaps, broker rules, and incorrect
> inputs can make the real result differ from the estimate.

## Current chart UI

![Expanded Risk Manager and Chart Tools on an XAUUSD demo chart](images/risk-manager-expanded.png)

The Risk Manager is at the upper left. **MARKET / ACCOUNT** shows the symbol,
time left in the candle, spread, estimated stop-loss risk across open positions,
and today's new-trade count. **TRADE** chooses side and order type.
**RISK / REWARD** sets the risk budget and target ratio. The line below shows
calculated lots and estimated loss at the actual Stop Loss. The screenshot has **NO TP**
selected and shows a reached daily limit; the panel will not arm another order.

![Collapsed Risk Manager with Chart Tools open](images/risk-manager-collapsed.png)

Click `[-]` in the Risk Manager title bar to reduce it to `R +`; click `R +` to
reopen it. The separate Chart Tools dock stays below it. Its `-` button reduces
the dock to `T +`. Each dock switch has ON/OFF text and a small status square:
blue means ON, grey means OFF.

## What it does

- Detects the chart symbol and the account balance or equity.
- Lets you risk either a percentage or a fixed amount in the account currency.
- Calculates lot size automatically from Entry → Stop Loss using MT5's own
  `OrderCalcProfit`, then rounds **down** to the broker's lot step.
- Refuses to force the broker minimum lot when that would exceed the chosen risk.
- Draws draggable Entry, Stop, and Target lines and shows the live R multiple.
- The target-mode switch above ENTER TRADE uses the selected R:R Take
  Profit, or choose **NO TP** to send the order without a broker TP.
- Labels the chart lines as `ENTRY 0R`, `SL -1R`, and live `TP +xR` so the
  reward multiple remains visible while adjusting the plan.
- Supports Market, Limit, and Stop orders for both Buy and Sell.
- Requires two clicks to trade: **ENTER TRADE**, then **CLICK AGAIN TO ENTER**.
- Plays MT5's native successful-operation sound after an order is accepted.
- Shows the current spread in native dark text, turning red only when high.
- Shows candle time remaining for the current chart timeframe.
- Shows total planned SL risk across open positions in money and as a percentage
  of balance/equity, and counts positions that have no SL.
- Enforces a **daily new-trade limit** (`InpMaxTradesPerDay`, default 2). Once the
  cap is reached the panel refuses to arm or send any new market or pending order
  — from both the auto-sized and manually dragged workflows — while still letting
  you manage or close positions already open. The `Trades today X / Y` count is
  shown beside the editable Limit field, and the counter resets at the start of
  each server trading day. Set the limit to `0` to disable it. A value already
  saved on a chart takes precedence over the new default.
- Lets you hover and select a candle to place SL beyond its low/high plus the
  current spread; TP then moves automatically to the selected R:R.
- For **Limit and Stop** orders, lets you set the trade from one candle. **PICK
  ENTRY** marks the hovered candle (just outside its wick) and, in a single click,
  places both the entry and the SL (beyond the protecting wick + one spread):
  - **Limit** shows a **FULL / 50%** toggle for the entry: FULL snaps to the
    candle's high or low (whichever is nearer price), 50% to its midpoint.
  - **Stop** has no toggle — the entry is the candle's breakout wick (Buy Stop at
    the high, Sell Stop at the low).

  The SL goes below the low for buys and above the high for sells; fine-tune it
  afterwards with PICK SL or by dragging the red line if you like. Buy entries add
  one live spread (the chart is drawn from Bid but a buy fills on the Ask), so the
  order triggers when the drawn candle level is touched; sells are exact. The order
  keeps its Limit/Stop mode and the target re-centres at the chosen R:R. Market
  orders track the live Ask/Bid.
- With `InpSpreadComp` on (default), the spread is treated as a cost, not reward:
  **1R is measured to the raw wick** (spread excluded), the stop sits one live
  spread beyond the wick, and the target is `1R × R:R + one spread` so a 3R plan
  still nets about 3R after paying the spread. This also applies when dragging.
  Because 1R is the raw wick, the lot is sized on the raw distance, so the real
  loss if stopped is slightly above the planned risk; the panel's estimated-loss
  figure shows that true (padded-stop) amount. Turn `InpSpreadComp` off to size
  and target on the full padded stop with no spread added to the target.
- Collapses to a small `R +` tab near the left chart edge; click it to expand the
  full Risk Manager panel.
- Provides a separate, collapsible **CHART TOOLS** dock whose **CANDLES**,
  **SESSIONS**, and **NEWS** buttons attach or remove the three Battlestation
  indicators (Candle Markers, Session Markers, News Markers). Each is
  independent, so News can be on with Sessions off. **HISTORY** shows or hides
  MT5's historical entry/exit arrows on this chart; it starts off for a clean
  chart and does not change trade records or open position levels. The dock
  stays on the left, beneath the expanded Risk Manager or its collapsed tab.
  When collapsed, it becomes a `T +` tab below it. Each tool shows its name with
  a small native MT5 chart-object status mark and a lit background when on; hover
  a switch for its ON/OFF state. Install and compile the three indicators before
  using their buttons.
- Hides and locks the Entry, Stop Loss, and Take Profit drawings while collapsed,
  then restores the same trade plan when expanded.
- Follows the current chart symbol/timeframe and restores panel preferences when
  that chart window changes market or timeframe.

The fixed-money option is called “money,” not “dollars,” because an account may
use USD, PHP, EUR, or another deposit currency. MT5 performs the conversion.

### Chart Tools switches

| Switch | ON | OFF |
| --- | --- | --- |
| **CANDLES** | Attaches Candle Markers to this chart. | Removes it and its own markers. |
| **SESSIONS** | Attaches Session Markers to this chart. | Removes its session and split lines. |
| **HISTORY** | Shows MT5's historical entry/exit arrows on this chart. | Hides those arrows. Trade records and open-position levels remain. |
| **NEWS** | Attaches News Markers (economic-calendar arrows), independent of SESSIONS. | Removes News Markers and its arrows. |

History starts OFF unless a saved preference for this chart says otherwise. If
you configured an indicator through its MT5 **Inputs** tab, removing it and
turning it on through the dock attaches a new instance with default inputs.

## Install it in MT5

1. In MT5, choose **File → Open Data Folder**.
2. Under `MQL5`, copy `src/Experts/SimpleRiskPanel.mq5` to
   `Experts/Battlestation/`.
3. Copy `src/Indicators/CandleMarkers.mq5`, `src/Indicators/SessionMarkers.mq5`,
   and `src/Indicators/NewsMarkers.mq5` to `Indicators/Battlestation/`.
4. Copy the repository's `src/Include/Battlestation` folder to
   `MQL5/Include/Battlestation`.
5. Press **F4** to open MetaEditor. Compile the EA and all three indicators with
   **F7**. Require `0 errors, 0 warnings` for each.
6. Return to MT5, refresh Navigator, and attach **SimpleRiskPanel** from
   **Expert Advisors > Battlestation** to a demo chart. Chart Tools can then
   attach the three indicators.
7. To send an order, enable **Allow Algo Trading** for the EA and MT5's main
   **Algo Trading** switch. Practice on a demo account first.

Instead of steps 2–5 you can compile headlessly, which also copies the fresh
`.ex5` into the repo: `scripts/build-ea.sh Experts/SimpleRiskPanel.mq5` on
Windows/Git-Bash, or `scripts/build-ea-wine.sh Experts/SimpleRiskPanel.mq5` on
Linux/Wine. Run it again for each indicator. Both require `0 errors, 0 warnings`.

The EA includes
`src/Include/Battlestation/Agents/RiskManagement/RiskManagementAgent.mqh`.
Keep the `Battlestation` folder structure intact when copying it into MT5.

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

   Or click **PICK ENTRY** (Limit and Stop modes) and click a candle to set the
   entry and SL together. In Limit mode the **FULL / 50%** toggle chooses the
   candle's high/low edge or its midpoint; a Stop uses the breakout wick. The SL is
   dropped beyond the opposite wick (+ one spread) — adjust it afterwards with PICK
   SL or the red line if needed. Buy entries include one spread so they fill when
   the drawn level is touched; sells are exact. Market mode tracks the Ask/Bid.
8. Read the calculated lot and estimated risk. Click **ENTER TRADE** once, verify
   everything, then click the orange **CLICK AGAIN TO ENTER** button to send it.

For Market mode, Entry follows the live Ask for buys or Bid for sells and cannot
be dragged. Limit and Stop modes unlock the Entry line.

The market row includes the current timeframe countdown, for example
`EURUSD M15 | 00:08:31 | 12 pt`. It uses the broker's trade-server clock.

## Moving between charts and symbols

The panel always reads MT5's current `_Symbol` and `_Period`. If you change the
symbol or timeframe in the same chart window, MT5 reloads the EA. Panel settings
and the Entry, Stop, and Target plan are restored using terminal global variables.
Price plans are keyed by chart and symbol, so changing timeframe keeps that
symbol's levels while EURUSD prices are never reused on XAUUSD. Unsafe stale
geometry is reset automatically.

MT5 EAs belong to chart windows, so one EA cannot visually jump between several
open windows. To have the panel everywhere, attach it to each chart or save a
chart template containing the EA and apply that template to your charts.

Use **CANDLES** and **SESSIONS** in Chart Tools to attach the indicators on the
current chart. MT5 permits indicators and one EA on the same chart.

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
- Each chart/symbol keeps its own saved price plan across timeframe changes.
  Unsafe stale plans reset instead of being restored.
- The daily trade count is account-wide for new trades and live pending orders
  bearing this panel's `InpMagic`, including those sent from other charts using
  the same magic number. It does not count trades placed by hand or by other
  EAs with different magic numbers. The day rolls over on broker/server time.

Those limits keep version 1 readable. Add features only after the demo workflow
is comfortable and the current file makes sense.
