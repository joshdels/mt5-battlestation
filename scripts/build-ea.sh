#!/usr/bin/env bash
#
# build-ea.sh - headless MetaEditor build for Battlestation EAs / indicators.
#
# Why this exists:
#   metaeditor64.exe compiles fine from the command line, but it CANNOT write the
#   .ex5 while the MT5 terminal is running - the terminal holds the output locked
#   and the compiler fails at the write stage with `error 119: EX5 write error`
#   (code generation still succeeds, so the log reads "0 errors" except for 119).
#   The only reliable headless fix is: stop the terminal, compile, restart it.
#
# What it does:
#   1. Locates metaeditor64.exe and the live MT5 data folder.
#   2. Syncs src/ into the data folder (Experts + Indicators + Include).
#   3. Stops a running terminal64 (remembering to relaunch it).
#   4. Compiles the requested source, decodes the UTF-16 build log.
#   5. Requires `0 errors, 0 warnings`; on success copies the fresh .ex5 back
#      into the repo next to its source, then relaunches the terminal.
#
# Usage:
#   scripts/build-ea.sh Experts/SimpleRiskPanel.mq5
#   scripts/build-ea.sh Indicators/SessionMarkers.mq5
#
set -uo pipefail

REL="${1:-}"
if [ -z "$REL" ]; then
  echo "usage: scripts/build-ea.sh <path under src/, e.g. Experts/SimpleRiskPanel.mq5>" >&2
  exit 2
fi

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/src/$REL"
[ -f "$SRC" ] || { echo "Source not found: $SRC" >&2; exit 2; }

MT5_DIR="/c/Program Files/MetaTrader 5"
MED="$MT5_DIR/metaeditor64.exe"
TERMINAL="$MT5_DIR/terminal64.exe"
[ -x "$MED" ] || { echo "metaeditor64.exe not found at $MED" >&2; exit 2; }

# Live data folder = the Terminal/<HASH>/MQL5 that actually has an Experts dir.
DATA=""
for d in "$APPDATA/MetaQuotes/Terminal/"*/MQL5; do
  [ -d "$d/Experts" ] && DATA="$d" && break
done
[ -n "$DATA" ] || { echo "No MT5 data folder with MQL5/Experts found under %APPDATA%" >&2; exit 2; }

# 1. Sync sources so #include <Battlestation/...> resolves from MQL5/Include.
mkdir -p "$DATA/Experts/Battlestation" "$DATA/Indicators/Battlestation" "$DATA/Include/Battlestation"
[ -d "$REPO/src/Experts" ]    && cp -f  "$REPO/src/Experts/"*.mq5     "$DATA/Experts/Battlestation/"    2>/dev/null
[ -d "$REPO/src/Indicators" ] && cp -f  "$REPO/src/Indicators/"*.mq5  "$DATA/Indicators/Battlestation/" 2>/dev/null
[ -d "$REPO/src/Include/Battlestation" ] && cp -rf "$REPO/src/Include/Battlestation/"* "$DATA/Include/Battlestation/" 2>/dev/null

# Map the repo-relative source to its synced copy (Experts/Indicators -> Battlestation/).
SUBDIR="${REL%%/*}"          # Experts | Indicators
FILE="${REL#*/}"             # SimpleRiskPanel.mq5
TARGET="$DATA/$SUBDIR/Battlestation/$FILE"
EX5_DATA="${TARGET%.mq5}.ex5"
EX5_REPO="${SRC%.mq5}.ex5"

# 2. Stop the terminal if running; remember so we can relaunch it.
RELAUNCH=0
if tasklist 2>/dev/null | grep -qi "terminal64.exe"; then
  echo "Stopping MT5 terminal to release the .ex5 lock..."
  taskkill //IM terminal64.exe //F >/dev/null 2>&1
  RELAUNCH=1
  sleep 3
fi

# 3. Compile. Invoke from inside the install dir (a bare invocation elsewhere has
#    been seen to no-op). Exit code is unreliable; the log is the source of truth.
# metaeditor64 is a Windows program: give it a Windows-style path it can write,
# NOT a Git-Bash /tmp/... path (which it silently fails to create, leaving an
# empty log and a false "failed" read).
LOG="$DATA/.build-ea.log"
rm -f "$LOG"
( cd "$MT5_DIR" && ./metaeditor64.exe /compile:"$TARGET" /inc:"$DATA" /log:"$LOG" >/dev/null 2>&1 )
sleep 1

RESULT="$(iconv -f UTF-16LE -t UTF-8 "$LOG" 2>/dev/null | tr -d '\r' | grep -E ': error|: warning|Result' )"
echo "---- build log ----"
echo "$RESULT"
echo "-------------------"

OK=0
echo "$RESULT" | grep -qE 'Result: 0 errors, 0 warnings' && [ -f "$EX5_DATA" ] && OK=1

# 4. On success copy the fresh binary back into the repo.
if [ "$OK" -eq 1 ]; then
  cp -f "$EX5_DATA" "$EX5_REPO"
  echo "OK: built and copied -> ${EX5_REPO#$REPO/}"
else
  echo "BUILD FAILED - .ex5 not copied. See log above." >&2
fi

# 5. Relaunch the terminal we stopped.
if [ "$RELAUNCH" -eq 1 ]; then
  echo "Relaunching MT5 terminal..."
  ( "$TERMINAL" >/dev/null 2>&1 & )
fi

[ "$OK" -eq 1 ] && exit 0 || exit 1
