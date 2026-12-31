#!/usr/bin/env bash
#
# build-ea-wine.sh - headless MetaEditor build on Linux via Wine.
#
# The sibling build-ea.sh targets Git-Bash on Windows. This variant drives the
# same MetaEditor headless compile through Wine, which is how this machine is set
# up (MT5 installed in a portable layout under a dedicated Wine prefix).
#
# What was learned getting this to work, and why each piece matters:
#   * WINEPREFIX must point at the MT5 prefix (~/.mt5 here), NOT the default
#     ~/.wine - otherwise C:\Program Files\MetaTrader 5 does not exist and the
#     compiler silently does nothing.
#   * The /compile path must be RELATIVE to the install dir. An absolute path
#     with spaces ("C:\Program Files\...") is re-split by MetaEditor's own arg
#     parser and the compile silently no-ops with no log. Running from inside
#     the install dir and passing MQL5\... sidesteps the spaces entirely.
#   * The exit code is unreliable; the UTF-16 build log is the source of truth.
#   * This portable terminal did not lock the .ex5, so stopping terminal64 was
#     not needed. If you ever hit `error 119: EX5 write error`, close the
#     terminal, re-run, then reopen it (see build-ea.sh for the rationale).
#
# Usage:
#   scripts/build-ea-wine.sh Experts/SimpleRiskPanel.mq5
#   scripts/build-ea-wine.sh Indicators/SessionMarkers.mq5
#
set -uo pipefail

REL="${1:-}"
if [ -z "$REL" ]; then
  echo "usage: scripts/build-ea-wine.sh <path under src/, e.g. Experts/SimpleRiskPanel.mq5>" >&2
  exit 2
fi

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/src/$REL"
[ -f "$SRC" ] || { echo "Source not found: $SRC" >&2; exit 2; }

export WINEPREFIX="${WINEPREFIX:-$HOME/.mt5}"
MT5_DIR="$WINEPREFIX/drive_c/Program Files/MetaTrader 5"
MED="$MT5_DIR/MetaEditor64.exe"
DATA="$MT5_DIR/MQL5"
[ -x "$MED" ] || { echo "MetaEditor64.exe not found at: $MED" >&2; exit 2; }
[ -d "$DATA/Experts" ] || { echo "MQL5 data folder not found at: $DATA" >&2; exit 2; }

# 1. Sync sources so #include <Battlestation/...> resolves from MQL5/Include.
mkdir -p "$DATA/Experts/Battlestation" "$DATA/Indicators/Battlestation" "$DATA/Include/Battlestation"
[ -d "$REPO/src/Experts" ]    && cp -f  "$REPO/src/Experts/"*.mq5    "$DATA/Experts/Battlestation/"    2>/dev/null
[ -d "$REPO/src/Indicators" ] && cp -f  "$REPO/src/Indicators/"*.mq5 "$DATA/Indicators/Battlestation/" 2>/dev/null
[ -d "$REPO/src/Include/Battlestation" ] && cp -rf "$REPO/src/Include/Battlestation/"* "$DATA/Include/Battlestation/" 2>/dev/null

# Repo-relative path -> synced copy (Experts/Indicators/Scripts -> Battlestation/).
SUBDIR="${REL%%/*}"          # Experts | Indicators | Scripts
FILE="${REL#*/}"             # SimpleRiskPanel.mq5
REL_WIN="MQL5\\$SUBDIR\\Battlestation\\$FILE"   # relative, no spaces -> safe
TARGET="$DATA/$SUBDIR/Battlestation/$FILE"
EX5_DATA="${TARGET%.mq5}.ex5"
EX5_REPO="${SRC%.mq5}.ex5"
LOG="${TARGET%.mq5}.log"
rm -f "$LOG"

# 2. Compile from inside the install dir with a RELATIVE source path.
( cd "$MT5_DIR" && WINEDEBUG=-all timeout 180 wine MetaEditor64.exe "/compile:$REL_WIN" /log >/dev/null 2>&1 )

RESULT="$(iconv -f UTF-16LE -t UTF-8 "$LOG" 2>/dev/null | tr -d '\r' | grep -E ': error|: warning|Result')"
echo "---- build log ----"
echo "$RESULT"
echo "-------------------"

if echo "$RESULT" | grep -qE 'Result: 0 errors, 0 warnings' && [ -f "$EX5_DATA" ]; then
  cp -f "$EX5_DATA" "$EX5_REPO"
  echo "OK: built and copied -> ${EX5_REPO#$REPO/}"
  exit 0
fi
echo "BUILD FAILED - .ex5 not copied. See log above." >&2
exit 1
