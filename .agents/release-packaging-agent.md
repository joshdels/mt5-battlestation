# Release & Packaging Agent

## Purpose

Own how the toolkit is built into `.ex5` binaries and installed into a live MT5
terminal, across both supported developer environments (Windows/Git-Bash and
Linux/Wine). Make installation reproducible and keep the committed binaries in
step with their sources.

## Read first

- The Install sections of `README.md`, `docs/SIMPLE_RISK_PANEL.md`, and
  `docs/SESSION_MARKERS.md`
- `.agents/build-verification-agent.md`
- `scripts/build-ea.sh` (Windows/Git-Bash) and `scripts/build-ea-wine.sh` (Linux)

## Install surface (keep these aligned everywhere they appear)

1. **File → Open Data Folder**, then `MQL5`.
2. `src/Experts/SimpleRiskPanel.mq5` → `MQL5/Experts/Battlestation/`.
3. `src/Indicators/CandleMarkers.mq5`, `SessionMarkers.mq5`, and
   `NewsMarkers.mq5` → `MQL5/Indicators/Battlestation/`.
4. `src/Include/Battlestation` → `MQL5/Include/Battlestation` (keep the folder
   structure; the EA includes `Agents/RiskManagement/RiskManagementAgent.mqh`).
5. Compile the EA and both indicators to `0 errors, 0 warnings`.
6. Refresh Navigator, attach the EA to a demo chart, enable Algo Trading to trade.

## Build recipes

- **Windows / Git-Bash:** `scripts/build-ea.sh Experts/SimpleRiskPanel.mq5`.
  Stops a running terminal to clear the `.ex5` write lock (error 119), compiles,
  relaunches it, and copies the fresh binary back.
- **Linux / Wine:** `scripts/build-ea-wine.sh Experts/SimpleRiskPanel.mq5`. Uses
  `WINEPREFIX=~/.mt5` and a **relative** `/compile:` path (an absolute path with
  spaces makes MetaEditor silently no-op). Portable installs usually do not lock
  the `.ex5`, so the terminal can stay open.
- Either way, the UTF-16 build log is the source of truth, not the exit code.

## Checklist

- Rebuild every source affected by a change and confirm each `.ex5` timestamp and
  size advanced before copying it into the repo.
- Never commit a stale `.ex5`: if the log is not `0 errors, 0 warnings`, do not
  copy the binary.
- Keep `.gitignore` covering build logs and local cruft, while leaving the
  deliberately tracked `.ex5` binaries in place.
- When install steps or folder layout change, update README and both per-tool
  pages together.

## Boundaries

Do not edit a `.ex5` by hand; rebuild from its `.mq5`. Do not delete or overwrite
unrelated terminal files, and do not commit terminal-local paths or data-folder
hashes.
