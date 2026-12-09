# CallnFax test helper: simulate a first launch of the CallnFax account gate.
# Removes the stored CallnFax app password from Windows Credential Manager (target "CallnFax/callnfax.com")
# and the gate record (callnfax-gate.ini) from the profile folder, and resets the welcome-slides flag
# (HKCU\Software\callnfax\callnfax firstLaunch=1). Nothing else is touched.
# Usage: powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Reset-CallnFaxGate.ps1
$ErrorActionPreference = 'Stop'

if (Get-Process callnfax -ErrorAction SilentlyContinue) {
    Write-Host "CallnFax is running. Quit it first (right-click its icon by the clock, then Quit)." -ForegroundColor Yellow
    exit 1
}

Add-Type -Namespace CallnFax -Name Cred -MemberDefinition @'
[DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
public static extern bool CredDeleteW(string target, int type, int flags);
'@

$target = 'CallnFax/callnfax.com'
if ([CallnFax.Cred]::CredDeleteW($target, 1, 0)) {
    Write-Host "Removed the CallnFax app password from Windows Credential Manager."
} else {
    Write-Host "No CallnFax app password was stored in Windows Credential Manager."
}

$ini = Join-Path $env:LOCALAPPDATA 'callnfax\callnfax-gate.ini'
if (Test-Path $ini) {
    Remove-Item $ini
    Write-Host "Removed the gate record: $ini"
} else {
    Write-Host "No gate record found ($ini)."
}
# The "welcome slides already seen" flag lives in the Windows registry, not in the profile folder,
# so a fresh profile alone would skip the slides. Setting it back to 1 makes them show again.
$appKey = 'HKCU:\Software\callnfax\callnfax'
if (-not (Test-Path $appKey)) { New-Item -Path $appKey -Force | Out-Null }
New-ItemProperty -Path $appKey -Name 'firstLaunch' -Value 1 -PropertyType DWord -Force | Out-Null
Write-Host "Welcome slides will show again (first-launch flag reset)."

Write-Host "Done. The next start of CallnFax shows the welcome slides (on a fresh profile), then the CallnFax login screen." -ForegroundColor Green
