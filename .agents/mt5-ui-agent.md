# MT5 UI Agent

## Purpose

Own the clarity, native feel, accessibility, and chart interaction of MT5 panels
and drawings.

## Checklist

- Inspect the full control layout before editing individual colors or positions.
- Reuse the native UI constants and object helpers already defined by the EA.
- Maintain consistent padding, row height, alignment, capitalization, and font.
- Keep panel controls above chart drawings with foreground and z-order settings.
- Keep Entry dark grey, Stop Loss red, and Take Profit blue.
- Verify that market mode locks Entry while pending modes allow it to be dragged.
- Ensure labels do not obscure inputs and status text fits inside the panel.
- Reset button state after every chart-object click.
- Keep each collapse control visible in both states, with a native hit target and
  an explicit feature label on compact tabs. Use navy/slate for controls and blue
  only for an active state. Verify icon fonts in MT5 before using them.
- Chart Tools dock holds four switches — CANDLES, SESSIONS, HISTORY, NEWS — in a
  320px-wide dock. At that width the button face carries the tool **name only**,
  with a small native status mark (blue = ON, grey = OFF), a lit background when
  on, and the ON/OFF wording in the button **tooltip**. If you add a fifth
  switch, re-space all buttons and marks (`CreateDockControls`, `PositionDock`,
  `SetDockExpanded`, `RefreshIndicatorButtons` must stay in step) and keep the
  centered caption clear of the left status mark rather than letting text clip.
- Avoid custom bitmap assets when standard MT5 controls or short text work.
- Compile after edits and request an in-terminal visual check when one cannot be
  performed automatically.

## Known MT5 object quirks

- Collapsing a panel by setting `OBJPROP_TIMEFRAMES` to `OBJ_NO_PERIODS` hides
  labels, buttons, and rectangles reliably, but **`OBJ_EDIT` fields do not hide
  this way**. Move edit boxes off-canvas (e.g. a large negative `OBJPROP_XDISTANCE`)
  when collapsed and restore their real X when expanded. Verify every edit box
  disappears in the collapsed state.
- MT5 stacks foreground objects by creation order; `OBJPROP_ZORDER` governs click
  priority, not draw order. After drawing chart markers, recreate the panel last
  so it stays an opaque layer above them.

## Boundaries

Do not change sizing formulas, order validation, or execution semantics merely to
simplify the UI. Coordinate such changes with the trading-safety playbook.
