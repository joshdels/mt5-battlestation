# Repository Agent Guide

## Mission

Build a reliable, beginner-readable MT5 battlestation from small MQL5 agents.
Protect trading safety first, preserve native MT5 behavior, and keep the chart UI
clear on both light and dark chart backgrounds.

## Read First

Before changing code, inspect:

1. `docs/ROADMAP.md`
2. The relevant document under `docs/`
3. `src/Include/Battlestation/Core/IAgent.mqh`
4. `src/Include/Battlestation/Core/AgentHost.mqh`
5. The files directly involved in the requested change

Use the specialist playbooks in `.agents/` when the work touches their scope:

- `.agents/mt5-ui-agent.md` for chart panels, controls, icons, and drawings.
- `.agents/trading-safety-agent.md` for sizing, validation, and order execution.
- `.agents/build-verification-agent.md` for compilation and release checks
  (Windows/Git-Bash and Linux/Wine recipes).
- `.agents/candle-scanner-agent.md` for pin detection, multi-symbol scheduling,
  saved watchlists, duplicate protection, and scanner alerts.
- `.agents/session-news-agent.md` for session/day/week/month lines, economic-
  calendar news arrows, and the shared panel NEWS switch contract.
- `.agents/documentation-agent.md` for keeping `README.md` and `docs/` in step
  with the code.
- `.agents/release-packaging-agent.md` for the build scripts, install surface,
  and keeping committed `.ex5` binaries matched to their sources.

## Project Layout

- `src/Experts/`: installable Expert Advisor entry points.
- `src/Include/Battlestation/Core/`: shared agent contracts and host context.
- `src/Include/Battlestation/Agents/`: self-contained runtime features.
- `src/Scripts/`: one-shot MT5 scripts; never place persistent trade UI here.
- `docs/`: user workflows, limitations, architecture, and roadmap.

## Architecture Rules

- A runtime agent represents one feature and follows `IAgent` when hosted by
  `AgentHost`.
- Keep Expert Advisor entry points small. Put reusable feature logic under
  `src/Include/Battlestation/Agents/<Feature>/`.
- Every chart object must have a unique feature prefix. Cleanup may delete only
  objects owned by that feature.
- Keep expensive work out of `OnTick`. Use event-driven updates or timers for UI
  refreshes that do not require tick-level precision.
- Preserve user drawings, chart settings, positions, orders, and terminal global
  variables that are not owned by this repository.

## Trading Safety Invariants

- `ExecuteOrder` (or an explicitly named equivalent) is the only path allowed to
  call order-sending methods.
- Require explicit user confirmation before sending an order. Do not remove the
  arm/confirm interaction without a direct requirement and a documented reason.
- Calculate symbol-aware loss with MT5 APIs such as `OrderCalcProfit`; do not use
  hard-coded pip-value assumptions.
- Round volume down to `SYMBOL_VOLUME_STEP`. Never force broker minimum volume if
  it would knowingly exceed planned risk.
- Validate side, entry, stop, target, positive prices, terminal trade permission,
  and the final broker result code.
- Treat gaps, slippage, commission, swap, and broker rejection as real limits;
  never describe calculated risk as guaranteed loss.
- Default testing and documentation to demo accounts.

## Native MT5 UI Rules

- Prefer standard chart objects (`OBJ_BUTTON`, `OBJ_EDIT`, `OBJ_LABEL`, and
  `OBJ_RECTANGLE_LABEL`) and restrained MT5-like system colors.
- Use `Tahoma` for panel text unless an existing component establishes another
  convention.
- Keep the panel in the foreground with `OBJPROP_BACK=false` and deliberate
  z-order values. Price drawings remain below the panel but stay selectable.
- Risk-plan colors are fixed unless the user requests otherwise:
  - Stop Loss: red
  - Take Profit: blue
  - Entry: orange (chosen for visibility over the earlier dark grey)
- Use color to communicate meaning or state, not as decoration. Text must remain
  sufficient to understand the control.
- Release `OBJ_BUTTON` state after click handling so controls do not remain
  visually pressed.
- For compact panel toggles, keep a visible text label and a native clickable
  chart object. Identify collapsed tabs by feature (`R +`, `T +`) and show both
  text and a restrained color mark for on/off state. Match the existing navy,
  slate, and light-grey panel theme; do not rely on unverified icon fonts.
- Keep layouts compact, aligned, and usable at common Windows display scaling.

## Editing Rules

- Preserve unrelated work in a dirty worktree.
- Make focused changes and update the relevant documentation when behavior or
  installation steps change.
- Source files are UTF-8. Avoid decorative Unicode in MQL5 controls unless it is
  verified in MetaTrader, because terminal font support varies.
- Do not edit a compiled `.ex5` directly. Rebuild it from the matching `.mq5`.
- Do not commit build logs or terminal-local paths unless specifically requested.

## Verification

For MQL5 changes:

1. Run `git diff --check`.
2. Compile the affected `.mq5` in MetaEditor. MetaEditor can also build headlessly
   from the command line; see `.agents/build-verification-agent.md` for the
   verified recipe (its exit code is unreliable — read the UTF-16 build log).
3. Require `0 errors, 0 warnings` unless a known warning is documented. Keep
   `#property version` at `1.00` or higher: a `0.x` major warns as incompatible
   with MQL5 Market.
4. Copy the newly generated `.ex5` into the matching `src/Experts/` location
   only after a successful build, and confirm its timestamp advanced.
5. For UI changes, manually verify foreground layering, button release, collapse
   behavior, line dragging, and readability on an MT5 chart.
6. For trading changes, test BUY and SELL plus Market, Limit, and Stop workflows
   on a demo account.

Report what was changed, which checks ran, the compiler result, and any manual
MT5 checks still required.
