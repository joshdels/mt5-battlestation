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
- Avoid custom bitmap assets when standard MT5 controls or short text work.
- Compile after edits and request an in-terminal visual check when one cannot be
  performed automatically.

## Boundaries

Do not change sizing formulas, order validation, or execution semantics merely to
simplify the UI. Coordinate such changes with the trading-safety playbook.
