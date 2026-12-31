# MT5 Battlestation

A small MetaTrader 5 toolkit for chart review and risk-based trade planning.
Start on a **demo account**. The Risk Manager estimates loss; gaps, slippage,
commission, swap, and broker rules can make the actual result different.

| Tool | Type | What it does |
| --- | --- | --- |
| [Risk Manager](docs/SIMPLE_RISK_PANEL.md) | Expert Advisor | Plans lot size from a stop, shows account risk, and requires two clicks to place a trade. |
| [Candle Markers](docs/CANDLE_MARKERS.md) | Indicator | Marks closed pin bars and doji candles on the current chart. |
| [Session Markers](docs/SESSION_MARKERS.md) | Indicator | Draws session and day/week/month separator lines. |
| [News Markers](docs/NEWS_MARKERS.md) | Indicator | Draws economic-calendar news arrows for the chart's currencies. |

## Risk Manager at a glance

The panel shows the chart's symbol, candle countdown, spread, open-position
stop-loss risk, and today's new-trade count. Choose a side and order type, enter
your risk, and adjust the Entry, Stop Loss, and optional Take Profit lines. The
default daily limit is **2 new trades**; an existing saved chart preference may
show a different limit.

![Expanded Risk Manager and Chart Tools on an XAUUSD demo chart](docs/images/risk-manager-expanded.png)

The **Chart Tools** dock has four switches — **CANDLES**, **SESSIONS**,
**HISTORY**, and **NEWS**. CANDLES, SESSIONS, and NEWS each attach or remove
their own indicator (Candle Markers, Session Markers, News Markers) and work
independently, so News can be on while Sessions is off. HISTORY shows or hides
MT5's historical trade arrows. Each button shows the tool name with a status mark
(blue = ON, grey = OFF) and a lit background; hover a button for its ON/OFF
state. The Risk Manager collapses to `R +`, and Chart Tools stays below it on the
left:

![Collapsed Risk Manager with Chart Tools still open](docs/images/risk-manager-collapsed.png)

The expanded screenshot shows a **NO TP** plan and a daily limit already reached,
so its **ENTER TRADE** button cannot arm another order. The screenshots show
demo-chart examples, not a trading recommendation.

## Session Markers across timeframes

On M30, Session Markers shows session opens and day/week boundaries, and the
separate News Markers indicator adds economic-calendar arrows. At H4 Session
Markers hides session opens; at Daily it switches to week/month boundaries, and
News Markers hides its arrows.

![Session Markers on an XAUUSD M30 demo chart](docs/images/session-markers-m30.png)

The [Session Markers guide](docs/SESSION_MARKERS.md) shows the H4 and Daily
examples and explains the GMT offset; the [News Markers guide](docs/NEWS_MARKERS.md)
covers the calendar requirements.

## Install

1. In MT5, choose **File > Open Data Folder**, then open `MQL5`.
2. Copy `src/Experts/SimpleRiskPanel.mq5` to
   `MQL5/Experts/Battlestation/`.
3. Copy `src/Indicators/CandleMarkers.mq5`, `src/Indicators/SessionMarkers.mq5`,
   and `src/Indicators/NewsMarkers.mq5` to `MQL5/Indicators/Battlestation/`.
4. Copy `src/Include/Battlestation` to `MQL5/Include/Battlestation`.
5. Open MetaEditor with **F4** and compile all four `.mq5` files with
   **0 errors, 0 warnings**. Refresh the MT5 Navigator and attach Risk Manager
   to a demo chart. Its Chart Tools dock can attach the three indicators.
6. To trade, enable **Allow Algo Trading** on the EA and MT5's main **Algo
   Trading** switch. Start on a demo account.

### Build from the command line (optional)

MetaEditor can compile headlessly, which copies the fresh `.ex5` back into the
repo for you. Pick the script for your environment:

- **Windows / Git-Bash:** `scripts/build-ea.sh Experts/SimpleRiskPanel.mq5`
- **Linux / Wine:** `scripts/build-ea-wine.sh Experts/SimpleRiskPanel.mq5`

Run the same command with `Indicators/CandleMarkers.mq5`,
`Indicators/SessionMarkers.mq5`, and `Indicators/NewsMarkers.mq5` for the
indicators. Both scripts require
`0 errors, 0 warnings` and read the UTF-16 build log as the source of truth.
See [`.agents/build-verification-agent.md`](.agents/build-verification-agent.md)
for the full recipe and gotchas.

See the linked tool guides for inputs, chart controls, safety limits, and the
optional script that applies a saved template to multiple charts. The
[roadmap](docs/ROADMAP.md) explains the MQL5 learning path.
