# MT5 Battlestation

A small MT5 toolkit with three beginner-friendly tools: chart markers for notable
candles, a risk panel for planning trades, and a local trade-performance
evaluator. Start on a demo account.

## Candle Markers

`CandleMarkers` is a chart indicator. It checks closed candles on the current
symbol and timeframe and draws a line through:

- pin bars: blue for bullish candles and yellow for bearish candles;
- doji candles: orange.

It is visual only. It does not scan other charts, send alerts, or place trades.
The markers are prompts to review price action, not buy or sell signals.

![Candle markers on USDJPY](docs/images/candle-markers-usdjpy.png)

![Candle markers on XAUUSD](docs/images/candle-markers-xauusd.png)

See [Candle Markers](docs/CANDLE_MARKERS.md) for installation and marker rules.

## Simple Risk Calculator

`SimpleRiskPanel` is an Expert Advisor that helps plan position size before a
trade. Choose BUY or SELL, set a percentage or money risk, then place the Entry,
Stop Loss, and Take Profit lines. It asks MT5 to estimate the loss from Entry to
Stop and uses that value to calculate a lot size, rounded down to the broker's
volume step.

The panel supports market and pending orders, shows the planned R:R, and requires
two clicks before it sends an order. Calculated risk is an estimate: gaps,
slippage, commission, swap, and broker rules can change the real result.

![Risk panel with a fixed target](docs/images/risk-panel-fixed-target.png)

The Take Profit can also be switched off for an uncapped trade plan:

![Risk panel with no take profit](docs/images/risk-panel-uncapped.png)

See [Simple Risk Panel](docs/SIMPLE_RISK_PANEL.md) for installation and safe use.

## Trade Evaluator

`TradeEvaluator` is a read-only Expert Advisor and local browser dashboard. The
EA records completed trades, preserves the first known stop, calculates realized
R, and draws a selected trade's risk, reward, entry, and exit directly on its MT5
chart. The dashboard adds a daily P&L calendar, date and pair filters, growth,
drawdown, statistics, pair performance, and a detailed ledger.

See [Trade Evaluator](docs/TRADE_EVALUATOR.md) for installation and use.

## Install

- Copy `src/Indicators/CandleMarkers.mq5` to
  `MQL5/Indicators/Battlestation/` for candle markers.
- Copy `src/Experts/SimpleRiskPanel.mq5` to
  `MQL5/Experts/Battlestation/` for the risk calculator.
- Copy `src/Experts/TradeEvaluator.mq5` and `TradeEvaluator.ex5` to
  `MQL5/Experts/Battlestation/` for trade review and analytics.
- Copy `src/Include/Battlestation` to `MQL5/Include/Battlestation`.
- Compile the `.mq5` files in MetaEditor, then test on a demo account.
