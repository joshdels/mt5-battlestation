# MT5 Battlestation

A small MetaTrader 5 toolkit for chart review and risk-based trade planning.
Start on a **demo account**. The Risk Manager estimates loss; gaps, slippage,
commission, swap, and broker rules can make the actual result different.

| Tool | Type | What it does |
| --- | --- | --- |
| [Risk Manager](docs/SIMPLE_RISK_PANEL.md) | Expert Advisor | Plans lot size from a stop, shows account risk, and requires two clicks to place a trade. |
| [Candle Markers](docs/CANDLE_MARKERS.md) | Indicator | Marks closed pin bars and doji candles on the current chart. |
| [Session Markers](docs/SESSION_MARKERS.md) | Indicator | Draws session, day/week/month, and economic-calendar markers. |

## Risk Manager at a glance

The panel shows the chart's symbol, candle countdown, spread, open-position
stop-loss risk, and today's new-trade count. Choose a side and order type, enter
your risk, and adjust the Entry, Stop Loss, and optional Take Profit lines. The
default daily limit is **2 new trades**; an existing saved chart preference may
show a different limit.

![Expanded Risk Manager and Chart Tools on an XAUUSD demo chart](docs/images/risk-manager-expanded.png)

The **Chart Tools** dock controls Candle Markers, Session Markers, and MT5's
historical trade arrows. Blue status marks mean ON; grey means OFF. The Risk
Manager collapses to `R +`, and Chart Tools stays below it on the left:

![Collapsed Risk Manager with Chart Tools still open](docs/images/risk-manager-collapsed.png)

The expanded screenshot shows a **NO TP** plan and a daily limit already reached,
so its **ENTER TRADE** button cannot arm another order. The screenshots show
demo-chart examples, not a trading recommendation.

## Session Markers across timeframes

On M30, Session Markers shows session opens, day/week boundaries, and available
calendar news. At H4 it hides session opens; at Daily it switches to week/month
boundaries and hides news arrows.

![Session Markers on an XAUUSD M30 demo chart](docs/images/session-markers-m30.png)

The [Session Markers guide](docs/SESSION_MARKERS.md) shows the H4 and Daily
examples and explains the GMT offset and calendar requirements.

## Install

1. In MT5, choose **File > Open Data Folder**, then open `MQL5`.
2. Copy `src/Experts/SimpleRiskPanel.mq5` to
   `MQL5/Experts/Battlestation/`.
3. Copy both `src/Indicators/CandleMarkers.mq5` and
   `src/Indicators/SessionMarkers.mq5` to `MQL5/Indicators/Battlestation/`.
4. Copy `src/Include/Battlestation` to `MQL5/Include/Battlestation`.
5. Open MetaEditor with **F4** and compile all three `.mq5` files with
   **0 errors, 0 warnings**. Refresh the MT5 Navigator and attach Risk Manager
   to a demo chart. Its Chart Tools dock can attach the two indicators.

See the linked tool guides for inputs, chart controls, safety limits, and the
optional script that applies a saved template to multiple charts. The
[roadmap](docs/ROADMAP.md) explains the MQL5 learning path.
