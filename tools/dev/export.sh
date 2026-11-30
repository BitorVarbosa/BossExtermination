#!/usr/bin/env bash
# Exports the Windows builds of Boss Extermination (the two presets of export_presets.cfg) through godot_locked.sh, checks
# what went into each PCK and, on request, runs each exported build: the BE_SMOKE=1 self-check
# (scripts/game/smoke_check.gd) and a normal launch closed after a few seconds. Run it from Git Bash, piped through cat.
# Details, sizes and timings: docs/status/integration_build.md.
#
# Usage: export.sh [PROJECT_PATH] [--only x86_64|arm64] [--no-export] [--smoke] [--launch] [--shots DIR] [--keep]
#   PROJECT_PATH  the project to export (default: the project holding this script). The builds go to
#                 PROJECT_PATH/builds/windows_x86_64/BossExtermination.exe and
#                 PROJECT_PATH/builds/windows_arm64/BossExtermination.exe
#                 (builds/ is gitignored except builds/.gdignore, which is created when missing).
#   --only ARCH   only this architecture (x86_64 or arm64).
#   --no-export   skip the export: check the builds already there (with --smoke / --launch).
#   --smoke       run each build with BE_SMOKE=1 BE_AUTOMATED=1, windowed off-screen at 1920x1080, with APPDATA in a
#                 fresh temporary folder (the real save is never touched): it must print "SMOKE OK", exit 0 and log no
#                 engine error.
#   --launch      launch each build normally (no BE_SMOKE, same APPDATA isolation) for LAUNCH_SECONDS, then close
#                 its window (WM_CLOSE, as the X button does): it must still run, quit by itself with exit code 0 and
#                 log no engine error. The window opens maximised (project setting), so it shows on the screen.
#   --shots DIR   captures go to DIR (an existing folder outside the project): smoke_<arch>.png (the smoke check's
#                 own capture, after its rounds) and launch_<arch>.png (PrintWindow of the normal launch: the menu).
#   --keep        keep the logs and the temporary APPDATA folders (their paths are printed).
#   --verdict CODE LOG   only judge one export: print "VERDICT finished" (exit 0) or "VERDICT unfinished" (exit 1)
#                 for the wrapper's exit code CODE and the export log LOG (tests/test_integration_tools.gd uses it).
# The Steam editor crashes at exit (139) in about a quarter of the texture-heavy runs, and the wrapper maps that only
# after a tool's result line, which an export never prints: an export whose log reached its last stage
# ("[ DONE ] savepack") with no error line counts as finished despite the crash, with an "EXPORT NOTE" line.
# Output: "TEMPLATES OK <dir>", then per architecture "EXPORT OK <arch> <bytes> bytes (<MB> MB) in <s> s",
#   "PCK OK <arch> ..." (the stored files against the project), "VERSION OK <arch> ..." (product name, version and
#   icon against project.godot), "SMOKE OK <arch> <s> s: <the build's SMOKE OK line>", "LAUNCH OK <arch> ...", each
#   with FAIL instead of OK on a failure, and last "EXPORT DONE" or "EXPORT FAILED <n>". Exit code: the failures.
# The export takes about 4 minutes per preset on the Windows-on-ARM laptop (the x86_64 editor runs emulated).

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WRAPPER="$SCRIPT_DIR/godot_locked.sh"
PROJECT="$(cd "$SCRIPT_DIR/../.." && pwd)"
ONLY=""
DO_EXPORT=1
DO_SMOKE=0
DO_LAUNCH=0
SHOTS=""
KEEP=0
EXPORT_TIMEOUT=1500
SMOKE_TIMEOUT=300
LAUNCH_SECONDS=10
CLOSE_SECONDS=20
EXE_NAME="BossExtermination.exe"
VERDICT_CODE=""
VERDICT_LOG=""

while [ $# -gt 0 ]; do
  case "$1" in
    --verdict) VERDICT_CODE="$2"; VERDICT_LOG="$3"; shift 3 ;;
    --only) ONLY="$2"; shift 2 ;;
    --only=*) ONLY="${1#--only=}"; shift ;;
    --no-export) DO_EXPORT=0; shift ;;
    --smoke) DO_SMOKE=1; shift ;;
    --launch) DO_LAUNCH=1; shift ;;
    --shots) SHOTS="$2"; shift 2 ;;
    --shots=*) SHOTS="${1#--shots=}"; shift ;;
    --keep) KEEP=1; shift ;;
    -h|--help) sed -n '2,/^$/p' "${BASH_SOURCE[0]}"; exit 0 ;;
    -*) echo "export.sh: unknown option $1" >&2; exit 64 ;;
    *) PROJECT="$1"; shift ;;
  esac
done

to_posix() { cygpath -u "$1" 2>/dev/null || printf '%s' "$1"; }
to_mixed() { cygpath -m "$1" 2>/dev/null || printf '%s' "$1"; }
to_windows() { cygpath -w "$1" 2>/dev/null || printf '%s' "$1"; }

PROJECT="$(to_posix "$PROJECT")"
PROJECT="${PROJECT%/}"
if [ ! -f "$PROJECT/project.godot" ] || [ ! -f "$PROJECT/export_presets.cfg" ]; then
  echo "export.sh: $PROJECT has no project.godot or export_presets.cfg" >&2
  exit 64
fi
if [ -n "$SHOTS" ]; then
  SHOTS="$(to_posix "$SHOTS")"
  case "$(to_mixed "$SHOTS")/" in "$(to_mixed "$PROJECT")"/*)
    echo "export.sh: --shots must be outside the project" >&2; exit 64 ;;
  esac
  [ -d "$SHOTS" ] || { echo "export.sh: --shots folder $SHOTS does not exist" >&2; exit 64; }
fi

# preset name | architecture | output folder (under builds/) | export template file
TARGETS=(
  "Windows Desktop|x86_64|windows_x86_64|windows_release_x86_64.exe"
  "Windows Desktop ARM64|arm64|windows_arm64|windows_release_arm64.exe"
)
if [ -n "$ONLY" ] && [ "$ONLY" != "x86_64" ] && [ "$ONLY" != "arm64" ]; then
  echo "export.sh: --only takes x86_64 or arm64" >&2; exit 64
fi

TMP_ROOT="$(to_posix "${TEMP:-/tmp}")"
FAILURES=0
fail() { echo "$1"; FAILURES=$((FAILURES + 1)); }
# The engine's error lines in a log (colours and carriage returns removed): a build must log none.
error_lines() {
  sed -E 's/\x1b\[[0-9;]*m//g' "$1" | tr -d '\r' | grep -E '^(ERROR|SCRIPT ERROR|USER ERROR|SHADER ERROR|USER SCRIPT ERROR):'
}
# Whether one export finished (status 0), from the wrapper's exit code ($1) and the export's log ($2): no error line,
# and exit 0 or the editor's crash at exit (139, or 134 on an abort) after the export's last stage.
export_finished() {
  [ -n "$(error_lines "$2")" ] && return 1
  [ "$1" -eq 0 ] && return 0
  { [ "$1" -eq 139 ] || [ "$1" -eq 134 ]; } || return 1
  sed -E 's/\x1b\[[0-9;]*m//g' "$2" | tr -d '\r' | grep -qE '\[ DONE \] savepack'
}
if [ -n "$VERDICT_LOG" ]; then
  if export_finished "$VERDICT_CODE" "$VERDICT_LOG"; then echo "VERDICT finished"; exit 0; fi
  echo "VERDICT unfinished"; exit 1
fi
# Bytes as megabytes with one decimal.
mb() { awk -v b="$1" 'BEGIN { printf "%.1f", b / 1048576 }'; }
# The Windows PID of the background process whose MSYS PID is $1 (empty when it is gone).
windows_pid() {
  local w=""
  for _ in 1 2 3 4 5; do
    w="$(cat "/proc/$1/winpid" 2>/dev/null)"
    [ -n "$w" ] && [ "$w" != "0" ] && break
    sleep 0.2
  done
  printf '%s' "$w"
}
# Writes the PowerShell helper of capture_window and check_exe (once per run) and prints its path.
ps_helper() {
  local script="$LOG_DIR/export_helper.ps1"
  if [ ! -f "$script" ]; then
    cat > "$script" <<'PS1'
param([string]$Mode, [string]$Target, [string]$Out, [string]$Template)
Add-Type -AssemblyName System.Drawing
if ($Mode -eq "capture") {
  Add-Type -ReferencedAssemblies System.Drawing @"
using System;
using System.Runtime.InteropServices;
public class DdCapture {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
}
"@
  [void][DdCapture]::SetProcessDPIAware()
  $p = Get-Process -Id ([int]$Target) -ErrorAction SilentlyContinue
  if ($p -eq $null -or $p.MainWindowHandle -eq [IntPtr]::Zero) { "no window"; exit 1 }
  $r = New-Object DdCapture+RECT
  [void][DdCapture]::GetWindowRect($p.MainWindowHandle, [ref]$r)
  $w = $r.R - $r.L; $h = $r.B - $r.T
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $g.GetHdc()
  $ok = [DdCapture]::PrintWindow($p.MainWindowHandle, $hdc, 2)
  $g.ReleaseHdc($hdc); $g.Dispose()
  $bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  "$($p.MainWindowTitle) ${w}x${h} printwindow=$ok"
} elseif ($Mode -eq "exe") {
  $v = (Get-Item -LiteralPath $Target).VersionInfo
  $md5 = [System.Security.Cryptography.MD5]::Create()
  $hash = {
    param($file)
    $ms = New-Object System.IO.MemoryStream
    [System.Drawing.Icon]::ExtractAssociatedIcon($file).ToBitmap().Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    [BitConverter]::ToString($md5.ComputeHash($ms.ToArray()))
  }
  $icon = if ((& $hash $Target) -ne (& $hash $Template)) { "custom" } else { "template" }
  "$($v.ProductName)|$($v.FileVersion)|$($v.ProductVersion)|$($v.FileDescription)|$icon"
}
PS1
  fi
  to_windows "$script"
}
# Captures the main window of Windows process $1 into the PNG $2 (PrintWindow, so an off-screen or covered window
# works); prints the PNG path and the window size, or why it failed.
capture_window() {
  local out
  out="$(powershell -NoProfile -ExecutionPolicy Bypass -File "$(ps_helper)" -Mode capture -Target "$1" \
      -Out "$(to_windows "$2")" 2>&1 | tr -d '\r' | tail -1)"
  if [ -f "$2" ]; then printf '%s (%s)' "$(to_mixed "$2")" "$out"; else printf 'failed: %s' "$out"; fi
}
# The exe's version resource and icon against project.godot: "VERSION OK ..." or a failure.
check_exe() {
  local arch="$1" exe="$2" template="$3" name version info product fver pver desc icon
  name="$(tr -d '\r' < "$PROJECT/project.godot" | sed -nE 's/^config\/name="(.*)"$/\1/p' | head -1)"
  version="$(tr -d '\r' < "$PROJECT/project.godot" | sed -nE 's/^config\/version="(.*)"$/\1/p' | head -1)"
  info="$(powershell -NoProfile -ExecutionPolicy Bypass -File "$(ps_helper)" -Mode exe -Target "$(to_windows "$exe")" \
      -Template "$(to_windows "$template")" 2>&1 | tr -d '\r' | tail -1)"
  IFS='|' read -r product fver pver desc icon <<< "$info"
  if [ "$product" != "$name" ] || [ "${fver#"$version"}" = "$fver" ] || [ "${pver#"$version"}" = "$pver" ]; then
    fail "VERSION FAIL $arch the exe says '$info', project.godot says '$name' $version"
  elif [ "$icon" != "custom" ]; then
    fail "VERSION FAIL $arch the exe still has the template's icon ($info)"
  else
    echo "VERSION OK $arch product '$product' $fver, description '$desc', project icon"
  fi
}

# --- Export templates (the wrapper's Godot; self-contained editors keep them in editor_data/) ---------------------
GODOT="${GODOT_EXE:-}"
if [ -z "$GODOT" ]; then
  for candidate in "/c/Program Files (x86)/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe" \
      "/d/Games/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"; do
    if [ -f "$candidate" ]; then GODOT="$candidate"; break; fi
  done
fi
GODOT="$(to_posix "$GODOT")"
EXPORT_APPDATA=""
if [ "$DO_EXPORT" -eq 1 ]; then
  if [ ! -f "$GODOT" ]; then echo "export.sh: Godot not found (set GODOT_EXE)" >&2; exit 64; fi
  version="$("$GODOT" --version 2>/dev/null | head -1 | tr -d '\r')"
  template_version="$(printf '%s' "$version" | sed -E 's/^([0-9]+(\.[0-9]+)+\.(stable|dev[0-9]*|alpha[0-9]*|beta[0-9]*|rc[0-9]*)).*/\1/')"
  godot_dir="$(dirname "$GODOT")"
  if [ -f "$godot_dir/._sc_" ] || [ -f "$godot_dir/_sc_" ]; then
    TEMPLATES="$godot_dir/editor_data/export_templates/$template_version"
  else
    # Not self-contained: the editor reads its templates from the real APPDATA, which the wrapper would hide.
    EXPORT_APPDATA="${APPDATA:-}"
    TEMPLATES="$(to_posix "$EXPORT_APPDATA")/Godot/export_templates/$template_version"
    echo "note: $GODOT is not self-contained; the export runs with the real APPDATA to find its templates"
  fi
  for target in "${TARGETS[@]}"; do
    IFS='|' read -r preset arch folder template <<< "$target"
    [ -n "$ONLY" ] && [ "$ONLY" != "$arch" ] && continue
    if [ ! -f "$TEMPLATES/$template" ]; then
      echo "TEMPLATES FAIL missing $TEMPLATES/$template (Godot $version)"
      echo "EXPORT FAILED 1"
      exit 1
    fi
  done
  echo "TEMPLATES OK $(to_mixed "$TEMPLATES") (Godot $version)"
fi

mkdir -p "$PROJECT/builds"
[ -f "$PROJECT/builds/.gdignore" ] || : > "$PROJECT/builds/.gdignore"
LOG_DIR="$(mktemp -d "$TMP_ROOT/dd_export_logs_XXXXXX")"

# --- PCK contents check (from the exporter's "Storing File: res://..." lines) ------------------------------------
check_pck() {
  local arch="$1" log="$2" stored="$LOG_DIR/stored_$1.txt"
  sed -E 's/\x1b\[[0-9;]*m//g' "$log" | grep -oE 'Storing File: res://[^ ]+' | sed 's/^Storing File: //' | sort -u > "$stored"
  local total; total=$(wc -l < "$stored")
  if [ "$total" -eq 0 ]; then fail "PCK FAIL $arch the export log lists no stored file"; return; fi
  local forbidden; forbidden="$(grep -E '^res://(tests|tools|docs|reference|builds)/|\.md$' "$stored" | head -5)"
  if [ -n "$forbidden" ]; then fail "PCK FAIL $arch non-game files stored: $(echo $forbidden)"; return; fi
  local missing=""
  for required in res://project.binary res://.godot/global_script_class_cache.cfg res://scenes/boot/boot.tscn.remap \
      res://data/config/game_config.tres.remap res://scripts/game/smoke_check.gd.remap; do
    grep -qxF "$required" "$stored" || missing="$missing $required"
  done
  if [ -n "$missing" ]; then fail "PCK FAIL $arch missing:$missing"; return; fi
  # Every content file of data/ is in (remapped), as many as the project holds.
  local data_project data_stored
  data_project=$(find "$PROJECT/data" -type f \( -name '*.tres' -o -name '*.res' \) | wc -l)
  data_stored=$(grep -cE '^res://data/.*\.(tres|res)(\.remap)?$' "$stored")
  if [ "$data_project" -ne "$data_stored" ]; then
    fail "PCK FAIL $arch data/ holds $data_project resources, the PCK $data_stored"; return
  fi
  # Every imported file of assets/ and ui/ is in (its .import remap).
  local imports_project imports_stored
  imports_project=$(find "$PROJECT/assets" "$PROJECT/ui" -type f -name '*.import' | wc -l)
  imports_stored=$(grep -cE '^res://(assets|ui)/.*\.import$' "$stored")
  if [ "$imports_project" -ne "$imports_stored" ]; then
    fail "PCK FAIL $arch assets/ and ui/ hold $imports_project imported files, the PCK $imports_stored"; return
  fi
  local scripts scenes imported licenses
  scripts=$(grep -cE '^res://scripts/.*\.gd(\.remap)?$' "$stored")
  scenes=$(grep -cE '\.tscn(\.remap)?$' "$stored")
  imported=$(grep -cE '^res://\.godot/imported/' "$stored")
  licenses=$(grep -cE '^res://assets/.*\.txt$' "$stored")
  echo "PCK OK $arch files=$total data=$data_stored scripts=$scripts scenes=$scenes imports=$imports_stored imported_blobs=$imported licenses=$licenses"
}

# --- Export ------------------------------------------------------------------------------------------------------
if [ "$DO_EXPORT" -eq 1 ]; then
  for target in "${TARGETS[@]}"; do
    IFS='|' read -r preset arch folder template <<< "$target"
    [ -n "$ONLY" ] && [ "$ONLY" != "$arch" ] && continue
    out="$PROJECT/builds/$folder/$EXE_NAME"
    mkdir -p "$(dirname "$out")"
    rm -f "$out" "${out%.exe}.pck" "${out%.exe}.console.exe"
    log="$LOG_DIR/export_$arch.log"
    started=$(date +%s)
    if [ -n "$EXPORT_APPDATA" ]; then
      BE_APPDATA="$EXPORT_APPDATA" bash "$WRAPPER" --timeout "$EXPORT_TIMEOUT" --headless --path "$(to_mixed "$PROJECT")" \
          --export-release "$preset" "$(to_mixed "$out")" > "$log" 2>&1
    else
      bash "$WRAPPER" --timeout "$EXPORT_TIMEOUT" --headless --path "$(to_mixed "$PROJECT")" \
          --export-release "$preset" "$(to_mixed "$out")" > "$log" 2>&1
    fi
    code=$?
    seconds=$(( $(date +%s) - started ))
    errors="$(error_lines "$log" | head -5)"
    if [ ! -f "$out" ]; then
      fail "EXPORT FAIL $arch no $EXE_NAME after $seconds s (exit $code; log $log)"
      [ -n "$errors" ] && echo "$errors"
      KEEP=1
      continue
    fi
    if ! export_finished "$code" "$log"; then
      if [ -n "$errors" ]; then
        fail "EXPORT FAIL $arch exit $code with errors (log $log):"
        echo "$errors"
      else
        fail "EXPORT FAIL $arch exit $code before the export finished (log $log)"
      fi
      KEEP=1
      continue
    fi
    if [ $code -ne 0 ]; then
      echo "EXPORT NOTE $arch the editor crashed at exit (code $code) after a complete export; treated as 0"
    fi
    bytes=$(stat -c %s "$out")
    template_bytes=$(stat -c %s "$TEMPLATES/$template")
    pck_bytes=$((bytes - template_bytes))
    echo "EXPORT OK $arch $bytes bytes ($(mb "$bytes") MB: template $(mb "$template_bytes") MB + PCK $(mb "$pck_bytes") MB)" \
        "in $seconds s -> $(to_mixed "$out")"
    check_pck "$arch" "$log"
    check_exe "$arch" "$out" "$TEMPLATES/$template"
  done
fi

# --- Running the builds ------------------------------------------------------------------------------------------
for target in "${TARGETS[@]}"; do
  IFS='|' read -r preset arch folder template <<< "$target"
  [ -n "$ONLY" ] && [ "$ONLY" != "$arch" ] && continue
  exe="$PROJECT/builds/$folder/$EXE_NAME"
  if [ "$DO_SMOKE" -eq 0 ] && [ "$DO_LAUNCH" -eq 0 ]; then continue; fi
  if [ ! -f "$exe" ]; then fail "RUN FAIL $arch no build at $(to_mixed "$exe")"; continue; fi

  if [ "$DO_SMOKE" -eq 1 ]; then
    appdata="$(mktemp -d "$TMP_ROOT/dd_smoke_appdata_${arch}_XXXXXX")"
    log="$LOG_DIR/smoke_$arch.log"
    shot=""
    [ -n "$SHOTS" ] && shot="$(to_windows "$SHOTS/smoke_$arch.png")" && rm -f "$SHOTS/smoke_$arch.png"
    started=$(date +%s)
    APPDATA="$(to_windows "$appdata")" BE_SMOKE=1 BE_AUTOMATED=1 BE_SMOKE_SHOT="$shot" timeout "$SMOKE_TIMEOUT" \
        "$exe" --resolution 1920x1080 --position -10000,-10000 > "$log" 2>&1
    code=$?
    seconds=$(( $(date +%s) - started ))
    result="$(tr -d '\r' < "$log" | grep -E '^SMOKE (OK|FAIL)' | tail -1)"
    errors="$(error_lines "$log" | head -5)"
    if [ $code -eq 0 ] && [ "${result#SMOKE OK}" != "$result" ] && [ -z "$errors" ] && [ -d "$appdata/BossExtermination" ]; then
      echo "SMOKE OK $arch $seconds s: $result"
      renderer="$(tr -d '\r' < "$log" | grep -m1 -E '^(OpenGL|Vulkan|D3D12)' )"
      [ -n "$renderer" ] && echo "  $renderer"
      [ -n "$shot" ] && echo "  capture: $(to_mixed "$SHOTS/smoke_$arch.png")"
    else
      fail "SMOKE FAIL $arch exit $code after $seconds s: ${result:-no SMOKE line} (log $log)"
      [ -n "$errors" ] && echo "$errors"
      [ -d "$appdata/BossExtermination" ] || echo "  user:// was not created under the temporary APPDATA $appdata"
      tr -d '\r' < "$log" | grep -E '^SMOKE (ERROR|FAIL|WARNING)' | head -10
      KEEP=1
    fi
    if [ "$KEEP" -eq 1 ]; then echo "  APPDATA kept: $(to_mixed "$appdata")"; else rm -rf "$appdata"; fi
  fi

  if [ "$DO_LAUNCH" -eq 1 ]; then
    appdata="$(mktemp -d "$TMP_ROOT/dd_launch_appdata_${arch}_XXXXXX")"
    log="$LOG_DIR/launch_$arch.log"
    started=$(date +%s)
    APPDATA="$(to_windows "$appdata")" "$exe" --position -10000,-10000 > "$log" 2>&1 &
    pid=$!
    alive=1
    for _ in $(seq "$LAUNCH_SECONDS"); do
      sleep 1
      if ! kill -0 "$pid" 2>/dev/null; then alive=0; break; fi
    done
    # The Windows PID is read now: right after the start it can still name a launcher process (the x86_64 build
    # under emulation on Windows on ARM gets a new PID once it runs).
    winpid="$(windows_pid "$pid")"
    code=-1
    closed=0
    capture=""
    if [ $alive -eq 1 ] && [ -n "$winpid" ]; then
      if [ -n "$SHOTS" ]; then
        rm -f "$SHOTS/launch_$arch.png"
        capture="$(capture_window "$winpid" "$SHOTS/launch_$arch.png")"
      fi
      taskkill //PID "$winpid" > /dev/null 2>&1
      for _ in $(seq "$CLOSE_SECONDS"); do
        sleep 1
        if ! kill -0 "$pid" 2>/dev/null; then closed=1; break; fi
      done
      if [ $closed -eq 0 ]; then taskkill //F //PID "$winpid" > /dev/null 2>&1; sleep 2; fi
    fi
    if kill -0 "$pid" 2>/dev/null; then
      kill -9 "$pid" 2>/dev/null
      code=-2
    else
      wait "$pid" 2>/dev/null
      code=$?
    fi
    seconds=$(( $(date +%s) - started ))
    errors="$(error_lines "$log" | head -5)"
    if [ $alive -eq 1 ] && [ $closed -eq 1 ] && [ $code -eq 0 ] && [ -z "$errors" ]; then
      echo "LAUNCH OK $arch ran ${LAUNCH_SECONDS} s, closed by WM_CLOSE with exit code 0 ($seconds s in all)"
      [ -n "$capture" ] && echo "  capture: $capture"
    else
      fail "LAUNCH FAIL $arch alive=$alive winpid=${winpid:-?} closed=$closed exit=$code (log $log)"
      [ -n "$errors" ] && echo "$errors"
      KEEP=1
    fi
    if [ "$KEEP" -eq 1 ]; then echo "  APPDATA kept: $(to_mixed "$appdata")"; else rm -rf "$appdata"; fi
  fi
done

if [ "$KEEP" -eq 1 ]; then echo "logs kept: $(to_mixed "$LOG_DIR")"; else rm -rf "$LOG_DIR"; fi
if [ "$FAILURES" -eq 0 ]; then echo "EXPORT DONE"; else echo "EXPORT FAILED $FAILURES"; fi
exit "$FAILURES"
