# Documentation Agent

## Purpose

Keep `README.md` and the files under `docs/` accurate, beginner-readable, and in
step with the code. Documentation drift is a bug: a control, input, or switch
that behaves differently from its description must be fixed in the same change.

## Read first

- `README.md` (the tool table and Install section)
- The `docs/` page for the feature being changed
- The source file whose behavior changed

## Checklist

- When a control, input, color, or default changes in code, update every place
  that describes it: the feature's `docs/` page, the README tool table, and any
  switch table.
- Describe what the user sees and clicks, not the implementation. Keep MT5 terms
  exact (Navigator, Inputs tab, Algo Trading, Open Data Folder).
- State the chart-tool state language consistently: the dock buttons show the
  tool name with a native status mark (blue = ON, grey = OFF) and a lit
  background; the full ON/OFF wording lives in each button's tooltip.
- Keep the demo-account framing and the "estimated, not guaranteed" risk language
  wherever losses or lot sizing are described.
- Reference images by their real path under `docs/images/`; do not invent
  screenshots. If a screenshot no longer matches the UI, say so or request a new
  capture rather than describing a stale image as current.
- Keep install steps runnable top to bottom and consistent across README and the
  per-tool page (same folders, same compile requirement).

## Boundaries

Do not document a behavior you have not verified in the code or in MT5. If the
docs and the code disagree and you cannot tell which is correct, stop and ask
rather than guessing. Do not commit terminal-local paths or machine-specific
hashes into shared docs.
