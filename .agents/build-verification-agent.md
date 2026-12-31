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

## Automated build script

`scripts/build-ea.sh` wraps the whole verified recipe below into one command. It
finds the compiler and live data folder, syncs `src/`, **stops a running terminal
(then relaunches it)**, compiles, decodes the UTF-16 log, requires
`0 errors, 0 warnings`, and copies the fresh `.ex5` back into the repo.

```
scripts/build-ea.sh Experts/SimpleRiskPanel.mq5
scripts/build-ea.sh Indicators/SessionMarkers.mq5
```

Stopping the terminal is mandatory: see the gotcha under step 3. The script skips
the copy and exits non-zero if the log is not clean, so a stale `.ex5` is never
published.

### Linux / Wine

`scripts/build-ea.sh` targets Git-Bash on Windows. On a Linux box where MT5 runs
under Wine, use `scripts/build-ea-wine.sh` instead — same inputs, same clean-log
requirement, same copy-back:

```
scripts/build-ea-wine.sh Experts/SimpleRiskPanel.mq5
scripts/build-ea-wine.sh Indicators/SessionMarkers.mq5
```

Two Wine-specific gotchas are baked into that script:

- `WINEPREFIX` must point at the MT5 prefix (`~/.mt5` here), not the default
  `~/.wine`, or `C:\Program Files\MetaTrader 5` does not exist and the compiler
  silently does nothing.
- The `/compile:` path must be **relative** and run from inside the install dir
  (e.g. `/compile:MQL5\Experts\Battlestation\SimpleRiskPanel.mq5`). An absolute
  path containing spaces is re-split by MetaEditor and the compile no-ops with no
  log. A portable install usually does not lock the `.ex5`, so the terminal can
  stay open.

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
   **GOTCHA (error 119):** metaeditor64 cannot write the `.ex5` while
   `terminal64.exe` is running - the terminal locks the output and the compile
   ends in `(0,0) : error 119: EX5 write error` with `Result: 1 errors, 0
   warnings`, even though code generation reached 100%. It fails the same way
   when writing to an unrelated folder, so it is a running-terminal condition,
   not a per-file lock. Close the terminal before compiling, then relaunch it;
   `scripts/build-ea.sh` does this automatically.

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
