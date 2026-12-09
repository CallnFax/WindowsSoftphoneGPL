# CallnFax test helper: pretend the CallnFax account was last confirmed N days ago (no waiting needed).
#   8  -> the next start re-checks the account (7-day re-check)
#   11 -> with the internet off, the next start shows the "Please connect to the internet" banner (day 10)
#   15 -> with the internet off, the next start locks the app (day 14)
# Only the date in callnfax-gate.ini changes. The app password is not touched.
# Usage: powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Set-CallnFaxGateClock.ps1 -DaysSinceLastCheck 11
param([Parameter(Mandatory = $true)][double]$DaysSinceLastCheck)
$ErrorActionPreference = 'Stop'

if (Get-Process callnfax -ErrorAction SilentlyContinue) {
    Write-Host "CallnFax is running. Quit it first (right-click its icon by the clock, then Quit)." -ForegroundColor Yellow
    exit 1
}

$ini = Join-Path $env:LOCALAPPDATA 'callnfax\callnfax-gate.ini'
if (-not (Test-Path $ini)) {
    Write-Host "No gate record found ($ini). Sign in to the CallnFax account once first." -ForegroundColor Yellow
    exit 1
}

$nowMs = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
$confirmedMs = [int64]($nowMs - $DaysSinceLastCheck * 24 * 60 * 60 * 1000)
$lines = [System.Collections.Generic.List[string]](Get-Content $ini)
$section = ''
$seenConfirmed = $false; $seenAttempt = $false; $gateLine = -1
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\[(.+)\]$') { $section = $matches[1]; if ($section -eq 'gate') { $gateLine = $i } ; continue }
    if ($section -ne 'gate') { continue }
    if ($lines[$i] -match '^lastConfirmed=') { $lines[$i] = "lastConfirmed=$confirmedMs"; $seenConfirmed = $true }
    elseif ($lines[$i] -match '^lastAttempt=') { $lines[$i] = 'lastAttempt=0'; $seenAttempt = $true }
}
if ($gateLine -lt 0) { $lines.Add('[gate]'); $gateLine = $lines.Count - 1 }
if (-not $seenAttempt) { $lines.Insert($gateLine + 1, 'lastAttempt=0') }
if (-not $seenConfirmed) { $lines.Insert($gateLine + 1, "lastConfirmed=$confirmedMs") }
Set-Content -Path $ini -Value $lines -Encoding ascii

$when = [DateTimeOffset]::FromUnixTimeMilliseconds($confirmedMs).LocalDateTime
Write-Host ("Last confirmation now set to {0:g} ({1} days ago)." -f $when, $DaysSinceLastCheck) -ForegroundColor Green
