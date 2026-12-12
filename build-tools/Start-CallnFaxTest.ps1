# Start-CallnFaxTest.ps1 - starts the built CallnFax with a FRESH test profile.
# The current test profile (%LOCALAPPDATA%\callnfax) is renamed, never deleted, to
# %LOCALAPPDATA%\callnfax-<Tag>-<yyyyMMdd-HHmm>, so the factory config applies to a brand-new profile.
# Stock Linphone (%LOCALAPPDATA%\linphone) is never touched.
#     powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Start-CallnFaxTest.ps1
# Add -KeepProfile to start with the existing test profile instead.
# Add -PrepareOnly to set up the fresh profile without starting anything (e.g. to start the installed
# CallnFax from the Start menu next).

param([string]$Tag = 'old', [switch]$KeepProfile, [switch]$PrepareOnly)
$ErrorActionPreference = 'Stop'

$exe = 'C:\src\callnfax-desktop\build-desktop\OUTPUT\bin\callnfax.exe'
$qtBin = 'C:\Qt\6.10.3\msvc2022_64\bin'
$profileDir = Join-Path $env:LOCALAPPDATA 'callnfax'

if (Get-Process callnfax -ErrorAction SilentlyContinue) {
    throw 'CallnFax is still running. Quit it first (menu > Quit the app), then run this again.'
}
if (-not $PrepareOnly -and -not (Test-Path $exe)) { throw "Built app not found: $exe" }
# Check the drive first: without D:, Get-ChildItem -Directory fails with an unclear parameter error.
if (-not (Test-Path 'D:\')) {
    throw 'Plug in the backup drive (D:), then run this again.'
}
if (-not (Get-ChildItem 'D:\Backups' -Directory -Filter 'linphone-profile-*' -ErrorAction SilentlyContinue)) {
    throw 'No Linphone profile backup found in D:\Backups. Run Backup-LinphoneProfile.ps1 first.'
}

if (-not $KeepProfile -and (Test-Path $profileDir)) {
    $saved = "$profileDir-$Tag-$(Get-Date -Format 'yyyyMMdd-HHmm')"
    Rename-Item -Path $profileDir -NewName (Split-Path $saved -Leaf)
    Write-Host "Previous test profile saved as $saved"
}

if ($PrepareOnly) {
    Write-Host 'Fresh profile ready. Nothing was started: start CallnFax from the Start menu.'
    exit 0
}
$env:Path = "$qtBin;$env:Path"
Write-Host 'Starting CallnFax with a fresh profile...'
Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe)
