# Build-Upstream.ps1 - Phase 1: fetch Linphone Desktop 6.2.5 into C:\src\callnfax-desktop, create branch
# callnfax-branding, and build it UNMODIFIED as RelWithDebInfo with packaging on (NSIS .exe installer).
# Claude runs this one. Usage:
#     powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Build-Upstream.ps1 [-Stage all|clone|configure|build]
# Logs: C:\src\callnfax-desktop\build-logs\  (timings and disk usage in phase1-summary.txt)

param([ValidateSet('all', 'clone', 'configure', 'build')][string]$Stage = 'all', [int]$Jobs = 14, [string]$LogTag = 'phase1')

$ErrorActionPreference = 'Stop'
$Repo     = 'C:\src\callnfax-desktop'
$Tag      = '6.2.5'
$Upstream = 'https://gitlab.linphone.org/BC/public/linphone-desktop.git'
$Build    = "$Repo\build-desktop"
$Logs     = "$Repo\build-logs"
$QtKit    = 'C:/Qt/6.10.3/msvc2022_64'
$Msys     = 'C:\msys64'
$Summary  = "$Logs\$LogTag-summary.txt"
New-Item -ItemType Directory -Force $Logs | Out-Null

function Note($text) { $line = "{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $text; Write-Host $line; Add-Content -Path $Summary -Value $line }
function FreeGB { '{0:N1} GB free on C:' -f ((Get-PSDrive C).Free / 1GB) }
function FolderGB($p) { if (Test-Path $p) { '{0:N1} GB' -f ((Get-ChildItem $p -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum / 1GB) } else { 'n/a' } }
function Run($what, [scriptblock]$cmd) {
    $t = Get-Date; Note "START $what"
    $ErrorActionPreference = 'Continue'   # native tools write progress to stderr; judge by exit code only
    & $cmd
    if ($LASTEXITCODE -ne 0) { Note "FAILED $what (exit $LASTEXITCODE) after $([int]((Get-Date) - $t).TotalMinutes) min"; throw "$what failed" }
    Note "DONE  $what in $([int]((Get-Date) - $t).TotalMinutes) min; $(FreeGB)"
}

# ---------- 1. Clone (folder already holds build-tools\, so init + fetch instead of git clone) ----------
if ($Stage -in 'all', 'clone') {
    Note "Phase 1 clone: tag $Tag; $(FreeGB)"
    Set-Location $Repo
    if (-not (Test-Path "$Repo\.git")) {
        Run 'git init' { git init -q -b callnfax-branding $Repo }
        git -C $Repo remote add upstream $Upstream
    }
    Run "fetch tag $Tag" { git -C $Repo -c core.longpaths=true fetch --no-tags upstream "refs/tags/${Tag}:refs/tags/${Tag}" }
    Run 'checkout callnfax-branding at the tag' { git -C $Repo -c core.longpaths=true checkout -B callnfax-branding "refs/tags/$Tag" }
    # Keep local build folders out of git without committing anything in Phase 1.
    if (-not (Select-String -Path "$Repo\.git\info\exclude" -Pattern '^/build-desktop/' -Quiet)) { Add-Content "$Repo\.git\info\exclude" "`n/build-desktop/`n/build-logs/" }
    # feature-specs is not in 6.2.5's .gitmodules; the -c switch just makes sure it is skipped if ever present.
    Run 'submodules (recursive)' { git -C $Repo -c core.longpaths=true -c submodule."feature-specs".update=none -c submodule."external/feature-specs".update=none submodule update --init --recursive --jobs 8 }
    Note "Source tree size: $(FolderGB $Repo)"
}

# ---------- Build environment: MSYS2 tools + Qt + MSVC (vcvars64), for this process only ----------
if ($Stage -in 'all', 'configure', 'build') {
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    $vs = & $vswhere -version '[17.0,18.0)' -products * -requires Microsoft.VisualStudio.Workload.NativeDesktop -property installationPath | Select-Object -First 1
    if (-not $vs) { throw 'Visual Studio 2022 with the C++ desktop workload was not found.' }
    $pre = "$Msys\mingw64\bin;$Msys;$Msys\usr\bin;$($QtKit -replace '/', '\')\bin;C:\Program Files\CMake\bin;C:\Program Files\7-Zip"
    $envDump = cmd /c "set `"PATH=$pre;%PATH%`" && call `"$vs\VC\Auxiliary\Build\vcvars64.bat`" >nul && set"
    foreach ($l in $envDump) { if ($l -match '^([^=]+)=(.*)$') { Set-Item -Path "env:$($Matches[1])" -Value $Matches[2] } }
    $env:Qt6_DIR = "$QtKit/lib/cmake/Qt6"
    $env:DEPOT_TOOLS_WIN_TOOLCHAIN = '0'   # crashpad: use the installed Visual Studio, not Google's internal toolchain
    Note ("Tools: cmake {0}; ninja {1}; cl from {2}" -f ((cmake --version)[0] -replace 'cmake version ', ''), (ninja --version), (Get-Command cl).Source)
}

# ---------- 2. Configure ----------
if ($Stage -in 'all', 'configure') {
    Run 'cmake configure' {
        cmake -S $Repo -B $Build -G Ninja `
            -DCMAKE_BUILD_TYPE=RelWithDebInfo `
            -DENABLE_APP_PACKAGING=ON `
            -DENABLE_WINDOWS_MSI=OFF `
            "-DCMAKE_BUILD_PARALLEL_LEVEL=$Jobs" `
            -DCMAKE_C_COMPILER=cl.exe -DCMAKE_CXX_COMPILER=cl.exe -DCMAKE_RC_COMPILER=rc.exe `
            "-DCMAKE_MAKE_PROGRAM=C:/msys64/mingw64/bin/ninja.exe" `
            "-DCMAKE_PREFIX_PATH=$QtKit" `
            "-DPython3_EXECUTABLE=C:/msys64/mingw64/bin/python.exe" `
            *>&1 | Tee-Object -FilePath "$Logs\$LogTag-configure.log"
    }
}

# ---------- 3. Build + install + package ----------
if ($Stage -in 'all', 'build') {
    Run 'cmake build (target install, includes packaging)' {
        cmake --build $Build --target install --parallel $Jobs *>&1 | Tee-Object -FilePath "$Logs\$LogTag-build.log"
    }
    Note "Build folder size: $(FolderGB $Build)"
    $pk = Get-ChildItem "$Build\OUTPUT" -Recurse -Include *.exe, *.msi -File -ErrorAction SilentlyContinue | Where-Object { $_.FullName -match 'packages' }
    foreach ($p in $pk) { Note ("Package: {0} ({1:N0} MB)" -f $p.FullName, ($p.Length / 1MB)) }
    if (-not $pk) { Note 'No installer found under OUTPUT\packages' }
}
Note "Finished stage '$Stage'; $(FreeGB)"
