# Check-Toolchain.ps1 - READ-ONLY inventory of the CallnFax for Windows build toolchain.
# Installs nothing, changes nothing. Run:  powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Check-Toolchain.ps1

$ErrorActionPreference = 'SilentlyContinue'
$rows = New-Object System.Collections.Generic.List[object]

function Add-Row($tool, $required, $found, $version, $note) {
    $rows.Add([pscustomobject]@{ Tool = $tool; Required = $required; Found = $(if ($found) { 'yes' } else { 'NO' }); Version = $version; Where = $note })
}
function First-Line($s) { if ($s) { (($s | Out-String).Trim() -split "`r?`n")[0].Trim() } else { '' } }
function Find-Exe($name, [string[]]$extra) {
    $c = Get-Command $name -CommandType Application | Select-Object -First 1
    if ($c) { return $c.Source }
    foreach ($p in $extra) { if (Test-Path $p) { return $p } }
    return $null
}

# Visual Studio 2022 + workloads
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (Test-Path $vswhere) {
    $vs = & $vswhere -version '[17.0,18.0)' -products * -format json | ConvertFrom-Json | Select-Object -First 1
    if ($vs) {
        Add-Row 'Visual Studio 2022' '17.x' $true $vs.catalog.productDisplayVersion $vs.installationPath
        $ids = & $vswhere -version '[17.0,18.0)' -products * -requires Microsoft.VisualStudio.Workload.NativeDesktop -property instanceId
        Add-Row '  Desktop C++ workload' 'yes' ([bool]$ids) '' 'Microsoft.VisualStudio.Workload.NativeDesktop'
        $ids = & $vswhere -version '[17.0,18.0)' -products * -requires Microsoft.VisualStudio.Workload.Universal -property instanceId
        Add-Row '  UWP workload (SDK README)' 'listed' ([bool]$ids) '' 'Microsoft.VisualStudio.Workload.Universal'
        $ids = & $vswhere -version '[17.0,18.0)' -products * -requires Microsoft.VisualStudio.Component.VC.Llvm.Clang -property instanceId
        Add-Row '  C++ Clang tools (crash handler)' 'recommended' ([bool]$ids) '' 'Microsoft.VisualStudio.Component.VC.Llvm.Clang'
        $ids = & $vswhere -version '[17.0,18.0)' -products * -requires Microsoft.VisualStudio.Component.VC.ATL -property instanceId
        Add-Row '  C++ ATL' 'recommended' ([bool]$ids) '' 'Microsoft.VisualStudio.Component.VC.ATL'
    } else { Add-Row 'Visual Studio 2022' '17.x' $false '' 'vswhere found, no VS 2022 instance' }
    $other = & $vswhere -all -products * -format json | ConvertFrom-Json
    foreach ($o in $other) { if ($o.catalog.productDisplayVersion -notlike '17.*') { Add-Row '  (other VS instance)' 'info' $true $o.catalog.productDisplayVersion $o.installationPath } }
} else { Add-Row 'Visual Studio 2022' '17.x' $false '' 'vswhere.exe not found' }

# Windows SDKs
$kits = 'C:\Program Files (x86)\Windows Kits\10\Include'
$sdks = (Get-ChildItem $kits -Directory | Where-Object Name -like '10.*' | Select-Object -ExpandProperty Name) -join ', '
Add-Row 'Windows 10/11 SDK' 'yes' ([bool]$sdks) $sdks $kits
Add-Row 'Windows 8.1 SDK (SDK README)' 'listed' (Test-Path 'C:\Program Files (x86)\Windows Kits\8.1\Include') '' 'C:\Program Files (x86)\Windows Kits\8.1'

# CMake (3.22+ for SDK, 3.30+ for MSI, NOT 4.x per README)
$p = Find-Exe 'cmake' @('C:\Program Files\CMake\bin\cmake.exe')
Add-Row 'CMake' '3.30+ and 3.x (not 4.x)' ([bool]$p) $(if ($p) { (First-Line (& $p --version)) -replace 'cmake version ', '' }) $p

# Ninja (path must have no spaces)
$p = Find-Exe 'ninja' @('C:\msys64\mingw64\bin\ninja.exe')
Add-Row 'Ninja' 'yes, path without spaces' ([bool]$p) $(if ($p) { First-Line (& $p --version) }) $p

# Git + long paths
$p = Find-Exe 'git' @()
Add-Row 'Git' 'yes' ([bool]$p) $(if ($p) { (First-Line (& $p --version)) -replace 'git version ', '' }) $p
if ($p) { $lp = & $p config --global core.longpaths; Add-Row '  git core.longpaths' 'true' ($lp -eq 'true') "$lp" 'git config --global' }
$reg = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name LongPathsEnabled).LongPathsEnabled
Add-Row 'Windows LongPathsEnabled' '1 (recommended)' ($reg -eq 1) "$reg" 'HKLM\...\FileSystem'

# MSYS2 and its tools
Add-Row 'MSYS2' 'yes' (Test-Path 'C:\msys64\usr\bin\bash.exe') '' 'C:\msys64'
# (MSYS2 is deliberately NOT added to the system PATH; the build script adds it for the build only.)

foreach ($t in @(
    @('python', 'Python 3', '--version'),
    @('perl', 'Perl', '-e "print $^V"'),
    @('nasm', 'NASM', '-v'),
    @('yasm', 'YASM', '--version'),
    @('doxygen', 'Doxygen', '--version'),
    @('meson', 'Meson (AV1)', '--version'),
    @('makensis', 'NSIS makensis (installer)', '/VERSION'),
    @('7z', '7-Zip', ''),
    @('gawk', 'gawk', '--version'),
    @('sed', 'sed', '--version'),
    @('patch', 'patch', '--version'),
    @('pkg-config', 'pkg-config', '--version'),
    @('bzip2', 'bzip2', '--help'),
    @('clang-cl', 'clang-cl (crash handler)', '--version'),
    @('gh', 'GitHub CLI', '--version'),
    @('dotnet', '.NET SDK (only for MSI)', '--version'),
    @('wix', 'WiX 5 (only for MSI)', '--version'),
    @('aqt', 'aqtinstall', 'version')
)) {
    $extra = @("C:\msys64\mingw64\bin\$($t[0]).exe", "C:\msys64\usr\bin\$($t[0]).exe", "C:\Program Files\7-Zip\$($t[0]).exe", "C:\Program Files\NSIS\$($t[0]).exe", "C:\Program Files (x86)\NSIS\$($t[0]).exe")
    $p = Find-Exe $t[0] $extra
    $v = ''
    if ($p -and $t[2]) { $v = First-Line (cmd /c "`"$p`" $($t[2]) 2>&1") }
    if ($p -and $t[0] -eq '7z') { $v = First-Line ((& $p | Select-Object -First 2) -join ' ') }
    Add-Row $t[0] $t[1] ([bool]$p) $v $p
}

# Python modules: the build uses MSYS2's Python; aqtinstall lives in your normal Python
$msysPy = 'C:\msys64\mingw64\bin\python.exe'
if (Test-Path $msysPy) {
    Add-Row 'MSYS2 Python (used by build)' 'yes' $true (First-Line (& $msysPy --version)) $msysPy
    foreach ($m in 'pystache', 'six') {
        & $msysPy -c "import $m" 2>$null | Out-Null
        Add-Row "  python module $m" 'yes' ($LASTEXITCODE -eq 0) '' $msysPy
    }
} else { Add-Row 'MSYS2 Python (used by build)' 'yes' $false '' $msysPy }
$py = Find-Exe 'python' @()
if ($py) {
    & $py -c "import aqt" 2>$null | Out-Null
    Add-Row '  python module aqt (Qt installer)' 'for Qt install' ($LASTEXITCODE -eq 0) '' $py
}

# Qt
$qtRoots = @('C:\Qt') + @("$env:USERPROFILE\Qt")
foreach ($root in $qtRoots) {
    if (Test-Path $root) {
        Get-ChildItem $root -Directory | Where-Object Name -match '^\d+\.\d+\.\d+$' | ForEach-Object {
            $ver = $_.Name
            Get-ChildItem $_.FullName -Directory | ForEach-Object {
                $kit = $_.FullName
                $mods = @('Qt6NetworkAuth', 'Qt6ShaderTools', 'Qt6Svg', 'Qt6Multimedia', 'Qt6LinguistTools', 'Qt6Pdf') | Where-Object { Test-Path "$kit\lib\cmake\$_" }
                Add-Row "Qt $ver $($_.Name)" '6.10.0+ msvc2022_64' $true ($mods -join ' ') $kit
            }
        }
    }
}
if (-not ($rows | Where-Object Tool -like 'Qt *')) { Add-Row 'Qt' '6.10.0+ msvc2022_64' $false '' 'C:\Qt not found' }
Add-Row 'env Qt6_DIR' 'set before build' ([bool]$env:Qt6_DIR) "$env:Qt6_DIR" ''

# Disk
$c = Get-PSDrive C
Add-Row 'Free space on C:' '~60 GB+' ($c.Free -gt 60GB) ('{0:N0} GB' -f ($c.Free / 1GB)) ''

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 250
