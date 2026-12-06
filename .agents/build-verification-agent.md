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

## Command-line build recipe (verified)

MetaEditor can compile headlessly, which avoids depending on a human having the
GUI open. The reliable sequence on this machine:

1. Find the compiler and the live data folder. They are not in the repo:
   - Compiler: `C:\Program Files\MetaTrader 5\metaeditor64.exe`
   - Data root: `%APPDATA%\MetaQuotes\Terminal\<HASH>\MQL5`
     (list `...\Terminal\*\MQL5\Experts` to find `<HASH>`).
2. Sync the repo into the data folder first. `#include <Battlestation/...>`
   resolves from `MQL5\Include`, so copy both:
   - `src\Experts\*.mq5`  -> `MQL5\Experts\Battlestation\`
   - `src\Include\Battlestation\*` -> `MQL5\Include\Battlestation\`
3. Invoke the compiler **from inside the MetaTrader install directory** (a bare
   invocation from elsewhere has been observed to return 0 and silently do
   nothing). Point `/inc` at the `MQL5` root and give `/log` an explicit path:

   ```
   cd "C:\Program Files\MetaTrader 5"
   ./metaeditor64.exe /compile:"<DATA>\MQL5\Experts\Battlestation\<EA>.mq5" \
                      /inc:"<DATA>\MQL5" /log:"<some>\build.log"
   ```

4. **Do not trust the process exit code.** MetaEditor returns non-zero even on a
   clean build. The build log is the source of truth. It is **UTF-16**; decode it
   (e.g. `iconv -f UTF-16LE -t UTF-8`) and read the final `Result:` line.
5. Confirm the `.ex5` modification time actually advanced. A stale timestamp or an
   unchanged byte size means the compile did not run; re-check paths and that no
   file lock is held, then retry.

## Known compiler rules

- `#property version` must be at least `1.0` for MQL5 Market compatibility. A
  `0.x` major triggers `warning 68: version '0.x' is incompatible with MQL5
  Market, must be xxx.yyy`. Version from `1.00` upward to keep `0 warnings`.

## Handoff

Report the exact compiler summary, the rebuilt artifact, and the remaining manual
terminal checks. Do not claim visual or trade-flow verification unless it was
actually performed in MT5.
