#!/usr/bin/env bash
# Serialized Godot CLI runner for Boss Extermination project copies (concurrent --import / runs corrupt .godot/).
# Inherited from DailyDungeonGodot (adapted there from UltraCrack / 2048Bosses). Run it from Git Bash, pipe through cat.
# Usage: godot_locked.sh [--timeout SECONDS] <godot args...>
#   e.g. godot_locked.sh --headless --path "$M" --import      (M = a mirror of the project, never the project itself)
#        godot_locked.sh --timeout 300 --headless --path "$M" res://tests/test_runner.tscn -- --tests=test_core
#
# - One lock per project path (the --path argument, else the current directory):
#   $TEMP/bossext_godot_<hash>.lock, <hash> = the first 8 hex digits of the md5 of the normalised absolute path
#   (drive-letter form, forward slashes, lower case). Waits for the lock (3 s polling, at most 40 min; a lock older
#   than its holder's time limit + 60 s, and at least 20 min, is stale and removed: the holder writes its limit into
#   the lock, so a whole-suite run with a long --timeout keeps it), then runs Godot with a time limit (default 600 s),
#   prints its output and releases the lock.
# - Isolation: APPDATA=$TEMP/bossext_appdata_<hash> (override with BE_APPDATA, or DD_APPDATA as before), so every
#   project copy has its own user:// and automated runs never touch the real save files. BE_AUTOMATED=1 tells the
#   game it runs under automation (no network time lookup); DD_AUTOMATED=1 is exported too, because the code
#   inherited from DailyDungeonGodot still reads that name until it is renamed.
# - GODOT_EXE overrides the Godot binary (default: the Steam edition 4.7.2 editor).
# Exit code: Godot's (124 = timeout, 99 = gave up waiting for the lock). The Steam editor binary sometimes segfaults
# at exit after the tool has printed its result (139); then the exit code comes from that result line (TESTS: n
# passed, m failed -> m; CHECK FAILED k -> k; any FAIL -> 1; OK, PASS -> 0: list below) and a note is printed.

# The Steam edition's editor on the known computers (the first that exists wins; GODOT_EXE overrides).
DEFAULT_GODOT="/c/Program Files (x86)/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
for candidate in "$DEFAULT_GODOT" \
    "/d/Games/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"; do
  if [ -f "$candidate" ]; then DEFAULT_GODOT="$candidate"; break; fi
done
LIMIT=600
POLL_SECONDS=3
MAX_WAIT_SECONDS=2400
STALE_SECONDS=1200

if [ "$1" = "--timeout" ]; then LIMIT="$2"; shift 2; fi

to_posix() { cygpath -u "$1" 2>/dev/null || printf '%s' "$1"; }
to_windows() { cygpath -w "$1" 2>/dev/null || printf '%s' "$1"; }

GODOT="$(to_posix "${GODOT_EXE:-$DEFAULT_GODOT}")"
TMP_ROOT="$(to_posix "${TEMP:-/tmp}")"

# The project path: the value of --path (or --path=...), else the current directory.
project=""
prev=""
for arg in "$@"; do
  if [ "$prev" = "--path" ]; then project="$arg"; break; fi
  case "$arg" in --path=*) project="${arg#--path=}"; break ;; esac
  prev="$arg"
done
[ -z "$project" ] && project="$(pwd)"
norm="$(cygpath -am "$project" 2>/dev/null || (cd "$project" 2>/dev/null && pwd) || printf '%s' "$project")"
norm="${norm%/}"
norm="$(printf '%s' "$norm" | tr '[:upper:]' '[:lower:]')"
hash="$(printf '%s' "$norm" | md5sum | cut -c1-8)"

LOCK="$TMP_ROOT/bossext_godot_${hash}.lock"
waited=0
until mkdir "$LOCK" 2>/dev/null; do
  # stale lock: older than its holder's limit + 60 s (at least STALE_SECONDS) -> remove
  held_limit="$(cat "$LOCK/limit" 2>/dev/null)"; case "$held_limit" in ''|*[!0-9]*) held_limit=0 ;; esac
  stale=$STALE_SECONDS; [ $((held_limit + 60)) -gt $stale ] && stale=$((held_limit + 60))
  if [ -d "$LOCK" ] && [ $(( $(date +%s) - $(stat -c %Y "$LOCK" 2>/dev/null || date +%s) )) -gt $stale ]; then
    echo "[godot_locked] removing stale lock $LOCK" >&2; rm -rf "$LOCK"; continue
  fi
  sleep $POLL_SECONDS; waited=$((waited + POLL_SECONDS))
  if [ $waited -gt $MAX_WAIT_SECONDS ]; then echo "[godot_locked] gave up waiting for lock $LOCK" >&2; exit 99; fi
done
trap 'rm -rf "$LOCK"' EXIT
printf '%s' "$LIMIT" > "$LOCK/limit"
trap 'exit 130' INT TERM
[ $waited -gt 0 ] && echo "[godot_locked] waited ${waited}s for lock" >&2

# isolate user:// (saves/settings) per project copy
APPDATA_OVERRIDE="${BE_APPDATA:-$DD_APPDATA}"
if [ -n "$APPDATA_OVERRIDE" ]; then
  APPDATA_DIR="$(to_posix "$APPDATA_OVERRIDE")"
else
  APPDATA_DIR="$TMP_ROOT/bossext_appdata_${hash}"
fi
mkdir -p "$APPDATA_DIR"
# The output is also kept in a log so a crash at exit can be told apart from a failed run (see below).
RUN_LOG="$TMP_ROOT/bossext_godot_${hash}_$$.log"
trap 'rm -rf "$LOCK" "$RUN_LOG"' EXIT
APPDATA="$(to_windows "$APPDATA_DIR")" BE_AUTOMATED=1 DD_AUTOMATED=1 timeout "$LIMIT" "$GODOT" "$@" 2>&1 | tee "$RUN_LOG"
code=${PIPESTATUS[0]}
[ $code -eq 124 ] && echo "[godot_locked] TIMEOUT after ${LIMIT}s" >&2
# The Steam edition's editor binary segfaults at exit in about 25 % of runs that loaded many textures, AFTER the
# tool printed its result (verified 2026-10-23; the official export templates exit cleanly). When that happens and a
# result line was printed, the exit code is taken from the last result line instead of the crash:
#   TESTS: n passed, m failed -> m (tests/test_runner.tscn); CHECK OK -> 0, CHECK FAILED k -> k (tools/check_scripts.gd)
#   INPUT OK -> 0 (tools/dev/write_project_input.gd); AUTOPLAY PASS -> 0, AUTOPLAY FAIL -> 1 (tools/autoplay.tscn)
#   SCREENSHOT OK -> 0, SCREENSHOT LIST -> 0, SCREENSHOT FAIL -> 1 (tools/screenshot.tscn)
#   SMOKE OK -> 0, SMOKE FAIL -> 1 (the DD_SMOKE=1 self-check, scripts/game/smoke_check.gd)
# A tool's other lines ("SCREENSHOT note: ...", "SHOT OK <state>", "SMOKE start ...") are not result lines.
# tests/test_integration_tools.gd checks the pattern and runs this mapping on a fake Godot that exits 139.
RESULT_PATTERN='^(TESTS: [0-9]+ passed, [0-9]+ failed|CHECK OK|CHECK FAILED [0-9]+|INPUT OK|AUTOPLAY (PASS|FAIL)|SCREENSHOT (OK|LIST|FAIL)( |$)|SMOKE (OK|FAIL)( |$))'
if [ $code -eq 139 ] || [ $code -eq 134 ]; then
  result="$(grep -E "$RESULT_PATTERN" "$RUN_LOG" | tail -1)"
  if [ -n "$result" ]; then
    case "$result" in
      TESTS:*) code="$(printf '%s' "$result" | sed -E 's/.* ([0-9]+) failed.*/\1/')" ;;
      "CHECK FAILED"*) code="$(printf '%s' "$result" | sed -E 's/CHECK FAILED ([0-9]+).*/\1/')" ;;
      "AUTOPLAY FAIL"*|"SCREENSHOT FAIL"*|"SMOKE FAIL"*) code=1 ;;
      *) code=0 ;;
    esac
    echo "[godot_locked] the editor binary crashed at exit after the result line; exit code $code taken from: $result" >&2
  fi
fi
exit $code
