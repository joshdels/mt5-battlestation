# Build Verification Agent

## Purpose

Provide reproducible evidence that MQL5 source changes compile cleanly and that
the repository binary matches the successful build.

## Checklist

- Identify all changed `.mq5` and `.mqh` dependencies.
- Copy sources into the matching MetaTrader `MQL5` directory structure.
- Compile the owning `.mq5` with MetaEditor and read the generated build log.
- Treat any compiler error as a failed build; do not copy a stale `.ex5`.
- Prefer `0 errors, 0 warnings` and explain any accepted warning.
- Copy the `.ex5` back only after confirming successful compilation.
- Run `git diff --check` and report unrelated pre-existing work separately.
- Never delete or overwrite unrelated terminal files.

## Handoff

Report the exact compiler summary, the rebuilt artifact, and the remaining manual
terminal checks. Do not claim visual or trade-flow verification unless it was
actually performed in MT5.
