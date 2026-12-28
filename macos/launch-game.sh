#!/bin/bash
# Launch a Windows game with a locally built Wine, retrying when Wine crashes during
# wined3d GL initialisation (an intermittent wow64/Rosetta crash, also seen in official builds).
# Usage: launch-game.sh <game dir> <exe> <log file the game writes> <text that marks a good start>
# Environment: WINE_PREFIX_DIR (Wine install prefix), X86LIBS (x86_64 dylibs), WINEPREFIX.
# Example (Syberia 2): launch-game.sh ".../app" Game.exe debug.log "Loading the .Cmo"
set -u
GAME_DIR=$1; EXE=$2; LOG=$3; MARK=$4
export DYLD_FALLBACK_LIBRARY_PATH="${X86LIBS:?set X86LIBS}"
export WINEDEBUG=-all
WINE="${WINE_PREFIX_DIR:?set WINE_PREFIX_DIR}/bin/wine"; WS="$WINE_PREFIX_DIR/bin/wineserver"
"$WINE" reg add 'HKCU\Software\Wine\WineDbg' /v ShowCrashDialog /t REG_DWORD /d 0 /f >/dev/null 2>&1
cd "$GAME_DIR"
for try in 1 2 3 4 5; do
  rm -f "$LOG"
  "$WINE" "$EXE" &
  ok=0
  for i in $(seq 1 30); do
    sleep 1
    if grep -q "$MARK" "$LOG" 2>/dev/null; then ok=1; break; fi
  done
  [ $ok = 1 ] && break
  "$WS" -k; sleep 1
done
wait
"$WS" -w
