# Backup-LinphoneProfile.ps1 - copies your stock Linphone profile to D:\Backups\linphone-profile-<date>.
# Run it YOURSELF in a normal PowerShell window (NOT inside the Claude app), with Linphone fully closed
# (right-click its tray icon > Quit):
#     powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Backup-LinphoneProfile.ps1
# Copies only; never deletes or changes anything in the profile.

$ErrorActionPreference = 'Stop'
if (Get-Process -Name linphone* -ErrorAction SilentlyContinue) {
    throw 'Linphone is still running. Quit it from the tray icon, then run this again.'
}
$dest = 'D:\Backups\linphone-profile-' + (Get-Date -Format 'yyyy-MM-dd_HHmm')
$sources = @(
    @{ From = "$env:LOCALAPPDATA\linphone"; To = "$dest\Local-linphone" },
    @{ From = "$env:APPDATA\linphone";      To = "$dest\Roaming-linphone" }
)
$copied = 0
foreach ($s in $sources) {
    if (Test-Path $s.From) {
        Write-Host "Copying $($s.From) -> $($s.To)"
        robocopy $s.From $s.To /E /COPY:DAT /R:1 /W:1 /NP /NFL /NDL | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "robocopy reported an error (code $LASTEXITCODE) for $($s.From)." }
        $a = Get-ChildItem $s.From -Recurse -File -Force | Measure-Object Length -Sum
        $b = Get-ChildItem $s.To   -Recurse -File -Force | Measure-Object Length -Sum
        Write-Host ("  original: {0} files, {1:N1} MB   backup: {2} files, {3:N1} MB" -f $a.Count, ($a.Sum/1MB), $b.Count, ($b.Sum/1MB))
        if ($a.Count -ne $b.Count -or $a.Sum -ne $b.Sum) { throw 'Backup does not match the original. Do not launch anything; tell Claude.' }
        $copied++
    } else { Write-Host "Not present (fine): $($s.From)" }
}
if ($copied -eq 0) { throw 'No Linphone profile found in %LOCALAPPDATA% or %APPDATA%.' }
Write-Host ""
Write-Host "Backup complete and verified: $dest" -ForegroundColor Green
