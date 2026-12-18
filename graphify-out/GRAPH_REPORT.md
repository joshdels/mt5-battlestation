# Graph Report - mt5-battlestation  (2026-12-18)

## Corpus Check
- Corpus is ~5,172 words - fits in a single context window. You may not need a graph.

## Summary
- 66 nodes · 83 edges · 8 communities
- Extraction: 77% EXTRACTED · 23% INFERRED · 0% AMBIGUOUS · INFERRED: 19 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Trading Safety & Risk Sizing
- Build Verification & Candle Scanner
- UI Agent Architecture
- Risk Panel: Fixed-Target TP
- Project Roadmap & Docs
- USDJPY Candle Markers View
- Risk Panel: Uncapped Mode
- XAUUSD Markers View

## God Nodes (most connected - your core abstractions)
1. `Candle Scanner Agent` - 9 edges
2. `Repository Agent Guide (AGENTS.md)` - 9 edges
3. `Simple Risk Panel Documentation` - 9 edges
4. `Trading Safety Agent` - 6 edges
5. `RISK MANAGER on-chart panel` - 6 edges
6. `MT5 UI Agent` - 5 edges
7. `MT5 Battlestation Beginner Roadmap` - 5 edges
8. `RISK MANAGER on-chart panel` - 5 edges
9. `Build Verification Agent` - 4 edges
10. `MT5 Battlestation README` - 4 edges

## Surprising Connections (you probably didn't know these)
- `Lego Agent Structure` --semantically_similar_to--> `IAgent Contract`  [INFERRED] [semantically similar]
  docs/ROADMAP.md → AGENTS.md
- `Candle Marker Color Meaning` --semantically_similar_to--> `Doji Classification`  [INFERRED] [semantically similar]
  docs/CANDLE_MARKERS.md → .agents/candle-scanner-agent.md
- `Risk-Plan Line Colors (Entry/SL/TP)` --semantically_similar_to--> `Native MT5 UI Rules`  [INFERRED] [semantically similar]
  .agents/mt5-ui-agent.md → AGENTS.md
- `Currency-Aware Position Sizing (OrderCalcProfit)` --semantically_similar_to--> `Lot Size Calculation (OrderCalcProfit)`  [INFERRED] [semantically similar]
  .agents/trading-safety-agent.md → docs/SIMPLE_RISK_PANEL.md
- `Candle Scanner Agent` --conceptually_related_to--> `CandleMarkers Indicator`  [INFERRED]
  .agents/candle-scanner-agent.md → README.md

## Hyperedges (group relationships)
- **Specialist Agent Playbooks** — _agents_mt5_ui_agent_agent, _agents_trading_safety_agent_agent, _agents_build_verification_agent_agent, _agents_candle_scanner_agent_agent, agents_guide [EXTRACTED 0.90]
- **Risk Panel Safety & Sizing Flow** — docs_simple_risk_panel_lot_sizing, docs_simple_risk_panel_spread_comp, docs_simple_risk_panel_daily_trade_limit, agents_executeorder [INFERRED 0.80]

## Communities (8 total, 0 thin omitted)

### Community 0 - "Trading Safety & Risk Sizing"
Cohesion: 0.21
Nodes (12): Trading Safety Agent, Two-Step Arm/Confirm Workflow, Currency-Aware Position Sizing (OrderCalcProfit), Spread Compensation (InpSpreadComp), ExecuteOrder (sole order-sending path), ApplyPanelTemplateToAllCharts Script, Central Risk-to-Lot Formula, Daily New-Trade Limit (InpMaxTradesPerDay) (+4 more)

### Community 1 - "Build Verification & Candle Scanner"
Cohesion: 0.18
Nodes (7): Build Verification Agent, Candle Scanner Agent, Scanner Checklist Board, CS_ Object Prefix Ownership, Doji Classification, Pin-Bar Detection Invariants, Candle Marker Color Meaning

### Community 2 - "UI Agent Architecture"
Cohesion: 0.32
Nodes (6): MT5 UI Agent, Risk-Plan Line Colors (Entry/SL/TP), AgentHost, Unique Feature Prefix for Chart Objects, Repository Agent Guide (AGENTS.md), IAgent Contract

### Community 3 - "Risk Panel: Fixed-Target TP"
Cohesion: 0.29
Nodes (8): Account & Market info section (EURUSD M15, Open SL risk 547.23 USD / 5.00%), Fixed Take Profit (TP 1:2.61 button / TP +2.67R level), Order controls (SELL, MARKET, PICK SL, ENTER TRADE, RESET), RISK MANAGER on-chart panel, Chart risk-plan levels (SL -1R red, ENTRY 0R grey, TP +2.67R blue), Risk settings (RISK %, 1.00, R:R 2.61, Calc risk 109.43 USD), Risk Panel Fixed Target Screenshot (MT5 EURUSD M15), SimpleRiskPanel Expert Advisor

### Community 4 - "Project Roadmap & Docs"
Cohesion: 0.38
Nodes (6): Candle Markers Documentation, MQL5 Language, MT5 Battlestation Beginner Roadmap, CandleMarkers Indicator, MT5 Battlestation README, SimpleRiskPanel Expert Advisor

### Community 5 - "USDJPY Candle Markers View"
Cohesion: 0.38
Nodes (7): CandleMarkers Indicator, MetaTrader 5 Terminal (ICMarketsSC Demo), Risk Manager Panel, Risk Plan Lines (BUY Entry and SL), USDJPY H4 Chart with Candle Markers Screenshot, SimpleRiskPanel Expert Advisor, USDJPY H4 Market Data

### Community 6 - "Risk Panel: Uncapped Mode"
Cohesion: 0.29
Nodes (7): Order controls (SELL, MARKET, PICK SL, ENTER TRADE), RISK MANAGER on-chart panel, Risk settings (RISK %, Calc risk), Risk Panel Uncapped Screenshot (MT5 chart), SimpleRiskPanel Expert Advisor, SL -1R and ENTRY 0R chart price lines, UNCAPPED lot sizing mode

### Community 7 - "XAUUSD Markers View"
Cohesion: 0.50
Nodes (5): CandleMarkers indicator (yellow pin markers on candles), ICMarketsSC demo account on XAUUSD H4 timeframe, Open positions panel (buy/sell trades across multiple symbols), Risk Manager chart panel (SimpleRiskPanel), MT5 XAUUSD H4 chart with candle markers and Risk Manager panel

## Knowledge Gaps
- **18 isolated node(s):** `Pin-Bar Detection Invariants`, `CS_ Object Prefix Ownership`, `Unique Feature Prefix for Chart Objects`, `MQL5 Language`, `RiskManagementAgent.mqh` (+13 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 22 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Repository Agent Guide (AGENTS.md)` connect `UI Agent Architecture` to `Trading Safety & Risk Sizing`, `Build Verification & Candle Scanner`, `Project Roadmap & Docs`?**
  _High betweenness centrality (0.120) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `RISK MANAGER on-chart panel` (e.g. with `SimpleRiskPanel Expert Advisor` and `SL -1R and ENTRY 0R chart price lines`) actually correct?**
  _`RISK MANAGER on-chart panel` has 2 INFERRED edges - model-reasoned connections that need verification._
- **What connects `Pin-Bar Detection Invariants`, `CS_ Object Prefix Ownership`, `Unique Feature Prefix for Chart Objects` to the rest of the system?**
  _18 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Why does `Candle Scanner Agent` connect `Build Verification & Candle Scanner` to `Trading Safety & Risk Sizing`, `UI Agent Architecture`, `Project Roadmap & Docs`?**
  _High betweenness centrality (0.119) - this node is a cross-community bridge._
- **Why does `Trading Safety Agent` connect `Trading Safety & Risk Sizing` to `Build Verification & Candle Scanner`, `UI Agent Architecture`?**
  _High betweenness centrality (0.073) - this node is a cross-community bridge._