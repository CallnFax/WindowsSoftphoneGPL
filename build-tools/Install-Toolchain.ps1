# Install-Toolchain.ps1 - installs what CallnFax for Windows needs to build (Linphone Desktop 6.2.5).
# Run it YOURSELF in a normal PowerShell window (NOT inside the Claude app):
#     powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Install-Toolchain.ps1
# Windows will ask for administrator approval (UAC) a few times: say Yes.
# It is safe to run again: anything already installed is skipped or updated in place.
# Expect 30-60 minutes and roughly 20 GB, most of it Visual Studio.

$ErrorActionPreference = 'Stop'
function Step($n, $text) { Write-Host ""; Write-Host "=== Step $n : $text ===" -ForegroundColor Cyan }
function Check-Exit($what) {
    if ($LASTEXITCODE -eq 3010) { Write-Host "$what needs a Windows restart. Finish this script, then restart before building." -ForegroundColor Yellow; return }
    if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189 -and $LASTEXITCODE -ne -1978335135) { throw "$what failed (exit code $LASTEXITCODE). Stop here and send me this window's text." }
}
# -1978335189 / -1978335135 = winget 'no newer version' / 'already installed', both fine.

Step 1 'Visual Studio 2022 Community with the C++ desktop and UWP workloads, Clang tools and ATL'
winget install --id Microsoft.VisualStudio.2022.Community -e --source winget --accept-package-agreements --accept-source-agreements `
  --override "--wait --passive --norestart --add Microsoft.VisualStudio.Workload.NativeDesktop --add Microsoft.VisualStudio.Workload.Universal --add Microsoft.VisualStudio.Component.VC.Llvm.Clang --add Microsoft.VisualStudio.Component.VC.ATL --includeRecommended"
Check-Exit 'Visual Studio 2022'

Step 2 'CMake 3.31.8 (upstream says: not CMake 4) and pin it so winget never upgrades it to 4.x'
winget install --id Kitware.CMake -e --version 3.31.8 --source winget --accept-package-agreements --accept-source-agreements
Check-Exit 'CMake'
winget pin add --id Kitware.CMake --version 3.31.* --force | Out-Null

Step 3 '7-Zip (the SDK build requires 7z.exe)'
winget install --id 7zip.7zip -e --source winget --accept-package-agreements --accept-source-agreements
Check-Exit '7-Zip'

Step 4 'MSYS2 into C:\msys64'
winget install --id MSYS2.MSYS2 -e --source winget --accept-package-agreements --accept-source-agreements
Check-Exit 'MSYS2'
if (-not (Test-Path 'C:\msys64\usr\bin\bash.exe')) { throw 'MSYS2 did not land in C:\msys64. Stop here and tell me.' }

Step 5 'MSYS2 self-update (runs twice on purpose; the first pass may only update pacman itself)'
& C:\msys64\usr\bin\bash.exe -lc 'pacman -Syu --noconfirm'
& C:\msys64\usr\bin\bash.exe -lc 'pacman -Syu --noconfirm'
Check-Exit 'MSYS2 update'

Step 6 'MSYS2 build tools: the list linphone-sdk installs itself, plus AV1, LDAP and NSIS tools'
$pkgs = @(
  # yasm: the mingw-w64 build was dropped from MSYS2; the plain MSYS one (like nasm and perl) is still there.
  # linphone-sdk requires it for VP8 (libvpx) and AV1.
  'base-devel', 'make', 'perl', 'bzip2', 'nasm', 'yasm', 'gawk', 'sed', 'patch', 'intltool',
  'mingw-w64-x86_64-toolchain', 'mingw-w64-x86_64-python', 'mingw-w64-x86_64-python-pip', 'mingw-w64-x86_64-python-six',
  'mingw-w64-x86_64-doxygen', 'mingw-w64-x86_64-graphviz', 'mingw-w64-x86_64-pkgconf',
  'mingw-w64-x86_64-libsystre', 'mingw-w64-x86_64-meson', 'mingw-w64-x86_64-ninja', 'mingw-w64-x86_64-nsis'
) -join ' '
& C:\msys64\usr\bin\bash.exe -lc "pacman -S --needed --noconfirm $pkgs"
Check-Exit 'MSYS2 packages'

Step 7 'Python module pystache for the MSYS2 Python (not packaged by MSYS2, so pip)'
& C:\msys64\mingw64\bin\python.exe -m pip install --break-system-packages pystache
Check-Exit 'pystache'

Step 8 'Qt 6.10.3 for MSVC 2022 64-bit with qtnetworkauth + qtshadertools, via aqtinstall, into C:\Qt (no Qt account)'
python -m pip install --user --upgrade aqtinstall
Check-Exit 'aqtinstall'
python -m aqt install-qt windows desktop 6.10.3 win64_msvc2022_64 -m qtnetworkauth qtshadertools --outputdir C:\Qt
Check-Exit 'Qt'

Step 9 'GitHub CLI (used later to create and push CallnFax/WindowsSoftphoneGPL)'
winget install --id GitHub.cli -e --source winget --accept-package-agreements --accept-source-agreements
Check-Exit 'GitHub CLI'

Step 10 'Git setting for long paths (the SDK tree is very deep)'
git config --global core.longpaths true
Check-Exit 'git config'

Write-Host ""
Write-Host "All steps finished. Close this window, open a NEW PowerShell window, and run:" -ForegroundColor Green
Write-Host "    powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Check-Toolchain.ps1" -ForegroundColor Green
Write-Host "Then tell Claude 'installs done' (a screenshot or copy of that table helps)." -ForegroundColor Green
