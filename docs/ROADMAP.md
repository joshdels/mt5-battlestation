# MT5 Battlestation — Beginner Roadmap

A learning path for building an MT5 toolkit: risk calculator, spread meter,
candlestick pattern highlighter, and an interactive risk/reward tool.

You write these in **MQL5**, MT5's built-in C-like language. You edit and
compile in **MetaEditor** (press F4 inside MT5, or Tools → MetaQuotes Language Editor).

---

## The 3 things you can build (know the difference first)

| Type        | Lives in folder | Good for                          | Our features |
|-------------|-----------------|-----------------------------------|--------------|
| Script      | `Scripts/`      | runs once, then stops             | practice     |
| Indicator   | `Indicators/`   | draws on the chart, runs forever  | spread, patterns |
| Expert (EA) | `Experts/`      | reacts to ticks + mouse, can trade| risk + RR tool |

You find these folders via MT5: **File → Open Data Folder → MQL5**.

---

## Learn in this order (each step is runnable)

- [ ] **Step 0 — MQL5 basics.** Variables, `if`, functions, arrays. Write a
      script that prints "hello" and the current price to the Experts log.
- [ ] **Step 1 — The lifecycle.** Learn `OnInit()`, `OnTick()`, `OnDeinit()`.
      Every program is just these events firing. Print inside each to see when.
- [ ] **Step 2 — Read the market.** `SymbolInfoDouble`, `SymbolInfoInteger`,
      `iOpen/iClose/iHigh/iLow`, `iTime`. → build the **Spread meter** (easiest).
- [ ] **Step 3 — Draw on the chart.** `ObjectCreate`, `OBJ_LABEL`, `OBJ_ARROW`,
      `OBJ_HLINE`. → build the **Candlestick pattern highlighter**.
- [ ] **Step 4 — Math on money.** Lot size = risk$ ÷ (stop distance × tick value).
      → build the **Risk calculator** (one number out, no drawing yet).
- [ ] **Step 5 — Mouse + drag.** `OnChartEvent`, `CHARTEVENT_OBJECT_DRAG`.
      Let the user drag a horizontal line and read its price. → the **RR tool**.
- [ ] **Step 6 — Assemble.** Combine them so dragging the stop line updates the
      lot size live. This is where the "Lego" structure in `/src` pays off.

Do them in order. Each one teaches exactly what the next one needs.

---

## Where to read (free, official first)

- **MQL5 Reference** (the dictionary — every function): https://www.mql5.com/en/docs
  - Event handlers: https://www.mql5.com/en/docs/event_handlers
  - Object functions (drawing): https://www.mql5.com/en/docs/objects
  - Chart events / drag: https://www.mql5.com/en/docs/chart_operations/chartevent
- **MQL5 Book** (free, written for beginners, read front to back):
  https://www.mql5.com/en/book
- **MQL5 Articles** — search "panel", "graphical interface", "chart events":
  https://www.mql5.com/en/articles
- **Forums** (ask + search real examples): https://www.mql5.com/en/forum
- **YouTube** — search "MQL5 tutorial for beginners", "MQL5 OnChartEvent drag".

Tip: when you see a function you don't know, paste its name into the MQL5 docs
search. That habit alone carries you most of the way.

---

## What "agents" means here (the structure in `/src`)

Each feature is one self-contained brick that plugs into a shared baseplate —
so you build and test one at a time without breaking the others. Ignore it
until **Step 6**; by then the files in `src/Include/Battlestation/` will make
sense. `SpreadAgent.mqh` is the fully-worked example to copy.

Start at Step 0. Don't skip ahead.

## Included tools

- **Candle Markers:** `src/Indicators/CandleMarkers.mq5` highlights pin bars and
  doji candles on the current chart; see `docs/CANDLE_MARKERS.md`.
- **Simple Risk Panel:** `src/Experts/SimpleRiskPanel.mq5` calculates position
  size and provides a confirmed order workflow; see `docs/SIMPLE_RISK_PANEL.md`.
- **Trade Evaluator:** a read-only MT5 trade recorder/chart reviewer
  plus a local browser dashboard for P&L calendar, growth, pair performance,
  filters, R results, and statistics; see `docs/TRADE_EVALUATOR.md` and the
  design plan in `docs/TRADE_EVALUATOR_PLAN.md`.
