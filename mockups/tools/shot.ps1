<#
.SYNOPSIS
  Renders mockup states headless with Edge to PNGs and prints the page's console errors.

.DESCRIPTION
  Opens index.html?shot=1&static=1#s=<screen>&st=<state> in headless Edge at 1920x1080 (the 960x540 canvas at x2;
  -Size 800x450 renders at 1600x900), writes shots\sNN_<state>.png and prints every console error / uncaught
  exception of the page (warnings with -Verbose). ?static=1 plays every animation to its end (fixed 1/60-s steps) and
  freezes idle loops, so shots are deterministic.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 1 -State 0
  powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 1 -All
  powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 5 -State a_800 -Size 800x450
  powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 1 -State 0 -At 0.5      # frozen 0.5 s into the entrance
  powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 1 -State 0 -Motion calm -Out shots\menu_calm.png
  powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 1 -FlowShot char_to_hunt -At 0.9     # the live flow, 0.9 s after Begin Hunt
#>
param(
  [Parameter(Mandatory = $true)] [string] $Screen,      # number (1-27, 99) or slug
  [string] $State = '0',                                # index (0-based) or state id
  [switch] $All,                                        # every state of the screen (states 0..N-1, run in parallel)
  [int] $Count = 0,                                     # with -All: how many states (default: read from the screen file)
  [string] $Size = '',                                  # '800x450' renders at 1600x900
  [string] $Motion = '',                                # full | calm | off
  [double] $At = -1,                                    # freeze the entrance at this many seconds (static mode)
  [int] $Scale = 0,                                     # force the integer scale
  [switch] $Live,                                       # no ?static=1: real (virtual-time) animation, shot at the end of the budget
  [switch] $SelfTest,                                   # ?selftest=1: run tools/selftest.js and shoot its report
  [switch] $Flow,                                       # ?play=1: the live flow from Boot (use -At to pick the moment)
  [string] $FlowShot = '',                             # ?fs=<moment>: tools/flowshot.js drives the live flow by mouse to a moment (-At: seconds after it)
  [int] $Budget = 4000,                                 # virtual time budget, ms
  [string] $Out = ''                                    # output PNG (single state)
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
if (-not (Test-Path $edge)) { $edge = 'C:\Program Files\Microsoft\Edge\Application\msedge.exe' }
if (-not (Test-Path $edge)) { Write-Error 'Edge (msedge.exe) not found'; exit 2 }
$shots = Join-Path $root 'shots'
New-Item -ItemType Directory -Force $shots | Out-Null

function Get-ScreenNum([string]$s) {
  if ($s -match '^\d+$') { return [int]$s }
  $f = Get-ChildItem (Join-Path $root 'screens') -Filter "*_$s.js" | Select-Object -First 1
  if ($f) { return [int]($f.Name.Substring(0, 2)) }
  throw "Unknown screen '$s'"
}
function Get-StateCount([int]$num) {
  # 1) the registry's own count: the page writes <body data-state-count="N"> when it shows a state (any way a screen
  #    builds its states: literal objects or helpers)
  $prof = Join-Path $env:TEMP ('be_count_' + [guid]::NewGuid().ToString('N'))
  $ErrorActionPreference = 'Continue'   # Edge writes to stderr; never let that abort the count
  try {
    $url = 'file:///' + ((Join-Path $root 'index.html') -replace '\\', '/') + "?shot=1&static=1#s=$num&st=0"
    $cp = Start-Process -FilePath $edge -ArgumentList @('--headless=new', '--disable-gpu', '--no-first-run', '--no-default-browser-check',
      '--disable-extensions', '--allow-file-access-from-files', '--virtual-time-budget=8000', "--user-data-dir=$prof", '--dump-dom', $url) `
      -NoNewWindow -PassThru -RedirectStandardOutput "$prof.dom.txt" -RedirectStandardError "$prof.err.txt"
    if (-not $cp.WaitForExit(45000)) { try { $cp.Kill() } catch {} }
    # the launcher exits before its child has finished writing the dump: read (shared) until the DOM is complete
    $txt0 = ''
    for ($k = 0; $k -lt 100; $k++) {
      try {
        $fs = [IO.File]::Open("$prof.dom.txt", 'Open', 'Read', 'ReadWrite')
        try { $txt0 = (New-Object IO.StreamReader($fs)).ReadToEnd() } finally { $fs.Close() }
      } catch { $txt0 = '' }
      if ($txt0 -match '</html>') { break }
      Start-Sleep -Milliseconds 100
    }
    Remove-Item -Force "$prof.dom.txt", "$prof.err.txt" -ErrorAction SilentlyContinue
    $m0 = [regex]::Match($txt0, 'data-state-count="(\d+)"')
    if ($m0.Success) { return [int]$m0.Groups[1].Value }
  } catch { } finally { Remove-Item -Recurse -Force $prof -ErrorAction SilentlyContinue }
  # 2) fallback: count state objects in the screen file
  $f = Get-ChildItem (Join-Path $root 'screens') -Filter ('{0:D2}_*.js' -f $num) | Select-Object -First 1
  if (-not $f) { return 1 }
  $txt = [IO.File]::ReadAllText($f.FullName)
  $n = ([regex]::Matches($txt, "(?m)^\s*\{\s*id:\s*'[^']*',\s*label:")).Count   # BE.screen({states: [{ id: '...', label:
  if ($n -eq 0) { $n = ([regex]::Matches($txt, "(?m)^\s*\['[a-z0-9_]+',\s*'")).Count }  # BE.todoScreen rows
  if ($n -eq 0) { $n = 1 }
  return $n
}

$num = Get-ScreenNum $Screen
$w = 1920; $h = 1080
if ($Size -eq '800x450') { $w = 1600; $h = 900 }
$query = @('shot=1')
if (-not $Live) { $query += 'static=1' }
if ($Motion) { $query += "motion=$Motion" }
if ($FlowShot) {
  # the flow snapshot: -At counts from the moment's action (fsat), not from the first state's entrance
  $query += "fs=$FlowShot"
  if ($At -ge 0) { $query += ('fsat=' + $At.ToString([Globalization.CultureInfo]::InvariantCulture)) }
  if (-not $Out) { $Out = "shots\flow_$FlowShot" + $(if ($At -ge 0) { '_' + $At.ToString([Globalization.CultureInfo]::InvariantCulture) } else { '' }) + '.png' }
  $Budget = [Math]::Max($Budget, 20000)
} elseif ($At -ge 0) { $query += ('at=' + $At.ToString([Globalization.CultureInfo]::InvariantCulture)) }
if ($Scale -gt 0) { $query += "scale=$Scale" }
if ($Flow) { $query += 'play=1' }
if ($Size) { $query += "size=$Size" }
if ($SelfTest) { $query += 'selftest=1'; if (-not $Out) { $Out = 'shots\selftest.png' }; $Budget = [Math]::Max($Budget, 30000) }
$base = 'file:///' + ((Join-Path $root 'index.html') -replace '\\', '/')

$states = @($State)
if ($All) { $c = if ($Count -gt 0) { $Count } else { Get-StateCount $num }; $states = 0..($c - 1) | ForEach-Object { "$_" } }

$jobs = @()
foreach ($st in $states) {
  $png = if ($Out -and -not $All) { if ([IO.Path]::IsPathRooted($Out)) { $Out } else { Join-Path $root $Out } } else { Join-Path $shots ('s{0:D2}_{1}.png' -f $num, $st) }
  $url = $base + '?' + ($query -join '&') + "#s=$num&st=$st"
  $prof = Join-Path $env:TEMP ('be_shot_' + [guid]::NewGuid().ToString('N'))
  $err = "$prof.err.txt"
  if (Test-Path $png) { Remove-Item $png -Force }
  $edgeArgs = @('--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1', "--window-size=$w,$h",
    "--virtual-time-budget=$Budget", '--run-all-compositor-stages-before-draw', '--no-first-run', '--no-default-browser-check',
    '--disable-extensions', '--disable-component-extensions-with-background-pages', '--allow-file-access-from-files',
    '--enable-logging=stderr', '--v=0', "--user-data-dir=$prof", "--screenshot=$png", $url)
  $p = Start-Process -FilePath $edge -ArgumentList $edgeArgs -NoNewWindow -PassThru -RedirectStandardError $err -RedirectStandardOutput "$prof.out.txt"
  $jobs += [pscustomobject]@{ P = $p; Png = $png; Err = $err; Prof = $prof; State = $st; Url = $url }
}

$failed = 0
foreach ($j in $jobs) {
  if (-not $j.P.WaitForExit(45000)) { try { $j.P.Kill() } catch {} ; Write-Host "TIMEOUT state $($j.State)" -ForegroundColor Red; $failed++ }
  Start-Sleep -Milliseconds 100
  $lines = @()
  if (Test-Path $j.Err) { $lines = Get-Content $j.Err -ErrorAction SilentlyContinue }
  $console = @()
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $ln = $lines[$i]
    if ($ln -match 'CONSOLE') {
      $msg = $ln
      # a console message may wrap onto the next lines until "source:"
      $k = $i
      while ($msg -notmatch 'source:' -and $k + 1 -lt $lines.Count) { $k++; $msg += ' ' + $lines[$k].Trim() }
      if ($msg -match 'chrome-extension://|edge://') { continue }
      if ($msg -match '\[BE\]' -and -not $VerbosePreference) { continue }
      $console += ($msg -replace '^\[[^\]]*\]\s*', '')
    }
  }
  $ok = Test-Path $j.Png
  $rel = $j.Png.Replace($root + '\', '')
  if ($ok) { Write-Host ("OK   {0}" -f $rel) -ForegroundColor Green } else { Write-Host ("FAIL {0} (no PNG)" -f $rel) -ForegroundColor Red; $failed++ }
  foreach ($c in $console) { Write-Host ("     console: " + $c) -ForegroundColor Yellow }
  if ($console.Count -gt 0) { $failed++ }
  Remove-Item -Recurse -Force $j.Prof -ErrorAction SilentlyContinue
  Remove-Item -Force $j.Err, "$($j.Prof).out.txt" -ErrorAction SilentlyContinue
}
exit $failed
