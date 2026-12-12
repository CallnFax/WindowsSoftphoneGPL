# CallnFax: sign the Windows build with the CallnFax Certum code-signing certificate (SimplySign Desktop).
#
# Run it AFTER the build has finished and AFTER you have logged in to SimplySign Desktop
# (one-time code from the SimplySign app). It signs, with SHA-256 and a Certum timestamp:
#   1. callnfax.exe       (in the installer's staging folder, before the installer is rebuilt)
#   2. Uninstall.exe      (signed by NSIS while it rebuilds the installer)
#   3. CallnFax-Setup-<version>.exe
# then verifies all three and prints PASS or FAIL for each.
# It never asks for, reads or stores a password, PIN or one-time code: SimplySign Desktop handles those.
#
# Usage:    powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Sign-CallnFax.ps1
# Optional: -Thumbprint <thumbprint>   when more than one Certum code-signing certificate is found.
# Result:   C:\src\callnfax-desktop\build-desktop\OUTPUT\Packages\signed\CallnFax-Setup-<version>.exe
# Note:     a new build replaces the staging folder with unsigned files; run this script again after every build.
param([string]$Thumbprint = '')
$ErrorActionPreference = 'Stop'

$Repo      = Split-Path -Parent $PSScriptRoot
$NsisDir   = Join-Path $Repo 'build-desktop\_CPack_Packages\win64\NSIS'
$OutDir    = Join-Path $Repo 'build-desktop\OUTPUT\Packages\signed'
$MakeNsis  = 'C:\msys64\mingw64\bin\makensis.exe'
$Timestamp = 'http://time.certum.pl'

function Fail([string]$text) { Write-Host ''; Write-Host $text -ForegroundColor Red; exit 1 }
function Step([string]$text) { Write-Host ''; Write-Host "== $text" -ForegroundColor Cyan }

# --- Tools -------------------------------------------------------------------------------------
$SignTool = Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\bin' -Filter signtool.exe -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match '\\x64\\' } | Sort-Object FullName | Select-Object -Last 1 -ExpandProperty FullName
if (-not $SignTool) { Fail 'signtool.exe was not found (it comes with the Windows SDK in Visual Studio).' }
if (-not (Test-Path $MakeNsis)) { Fail "makensis.exe was not found at $MakeNsis." }

# --- The build to sign -------------------------------------------------------------------------
$Project = Join-Path $NsisDir 'project.nsi'
if (-not (Test-Path $Project)) { Fail 'No installer build was found. Run the build first, then this script.' }
$outLine = Select-String -Path $Project -Pattern '^\s*OutFile\s+"(.+)"' | Select-Object -First 1
if (-not $outLine) { Fail "Could not read the installer name from $Project." }
$SetupPath = $outLine.Matches[0].Groups[1].Value -replace '/', '\'
$SetupName = Split-Path $SetupPath -Leaf
$Stage     = Join-Path $NsisDir ([IO.Path]::GetFileNameWithoutExtension($SetupName))
$AppExe    = Join-Path $Stage 'bin\callnfax.exe'
if (-not (Test-Path $AppExe)) { Fail "callnfax.exe was not found in $Stage. Run the build first, then this script." }
if ($SetupName -notmatch '^CallnFax-Setup-\d+\.\d+\.\d+\.exe$') {
    Write-Host "Warning: the installer name '$SetupName' is not the clean release name (CallnFax-Setup-x.y.z.exe)." -ForegroundColor Yellow
}
if (Get-Process callnfax -ErrorAction SilentlyContinue) {
    Write-Host 'Note: CallnFax is running. That is fine: this script only signs the files in the build folder.' -ForegroundColor Yellow
}

# --- Certificate -------------------------------------------------------------------------------
Step 'Looking for your Certum code-signing certificate (SimplySign Desktop must be logged in)'
$certs = @(Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert |
    Where-Object { $_.Issuer -match 'Certum' -and $_.NotAfter -gt (Get-Date) })
if ($Thumbprint) {
    $wanted = ($Thumbprint -replace '\s', '').ToUpper()
    $certs = @($certs | Where-Object { $_.Thumbprint -eq $wanted })
}
if ($certs.Count -eq 0) {
    Fail ('No valid Certum code-signing certificate was found. Log in to SimplySign Desktop with the one-time code ' +
          'from the SimplySign app, wait until it shows that you are connected, then run this script again.')
}
if ($certs.Count -gt 1) {
    Write-Host 'More than one Certum code-signing certificate was found:'
    $certs | ForEach-Object { Write-Host ("  {0}  valid until {1:yyyy-MM-dd}  {2}" -f $_.Thumbprint, $_.NotAfter, $_.Subject) }
    Fail 'Run the script again with -Thumbprint followed by the one to use.'
}
$Cert = $certs[0]
Write-Host ("Certificate: {0}" -f $Cert.Subject)
Write-Host ("Issued by:   {0}" -f $Cert.Issuer)
Write-Host ("Valid until: {0:yyyy-MM-dd}" -f $Cert.NotAfter)
Write-Host ("Thumbprint:  {0}" -f $Cert.Thumbprint)
Write-Host ("Will sign:   {0}" -f $SetupName)
$answer = Read-Host 'Is this the CallnFax certificate? Type Y and press Enter to sign (anything else stops)'
if ($answer -notmatch '^[Yy]$') { Fail 'Stopped. Nothing was signed.' }

# Native tools write warnings to the error stream; keep them as plain output instead of stopping the script.
function Invoke-Native([scriptblock]$block) {
    $ErrorActionPreference = 'Continue'
    & $block 2>&1 | ForEach-Object { "$_" }
}

function Sign-One([string]$path) {
    Invoke-Native { & $SignTool sign /sha1 $Cert.Thumbprint /fd SHA256 /tr $Timestamp /td SHA256 /d 'CallnFax' /du 'https://callnfax.com' $path } | Write-Host
    if ($LASTEXITCODE -ne 0) {
        Fail "Signing failed for $path. Check that SimplySign Desktop is still logged in, then run this script again."
    }
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$UninstallCopy = Join-Path $OutDir 'Uninstall.exe' # copy of the signed uninstaller, kept only to verify it

# --- 1. callnfax.exe ---------------------------------------------------------------------------
Step '1/3  Signing callnfax.exe'
Sign-One $AppExe

# --- 2. Uninstaller (signed by NSIS while it rebuilds the installer) ---------------------------
Step '2/3  Rebuilding the installer with a signed uninstaller'
$helper = Join-Path $NsisDir 'callnfax-sign-uninstaller.cmd'
@(
    '@echo off'
    "`"$SignTool`" sign /sha1 $($Cert.Thumbprint) /fd SHA256 /tr $Timestamp /td SHA256 /d CallnFax /du https://callnfax.com `"%~1`""
    'if errorlevel 1 exit /b 1'
    "copy /y `"%~1`" `"$UninstallCopy`" >nul"
) | Set-Content -Path $helper -Encoding Ascii

# Same installer script CPack used, with one line in front that signs the uninstaller as it is written.
$signedProject = Join-Path $NsisDir 'project-signed.nsi'
$bytes  = [IO.File]::ReadAllBytes($Project)
$bom    = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
$prefix = [Text.Encoding]::ASCII.GetBytes("!uninstfinalize '$helper `"%1`"' = 0`r`n")
$stream = [IO.File]::Create($signedProject)
try {
    if ($bom) { $stream.Write($bytes, 0, 3); $stream.Write($prefix, 0, $prefix.Length); $stream.Write($bytes, 3, $bytes.Length - 3) }
    else      { $stream.Write($prefix, 0, $prefix.Length); $stream.Write($bytes, 0, $bytes.Length) }
} finally { $stream.Close() }

if (Test-Path $UninstallCopy) { Remove-Item $UninstallCopy }
Push-Location $NsisDir
try {
    Invoke-Native { & $MakeNsis /V2 $signedProject } | Write-Host
    $nsisExit = $LASTEXITCODE
} finally { Pop-Location }
if ($nsisExit -ne 0) { Fail "Rebuilding the installer failed (makensis exit $nsisExit). Nothing was published." }
if (-not (Test-Path $UninstallCopy)) { Fail 'The uninstaller was not signed. Nothing was published.' }

# --- 3. Installer ------------------------------------------------------------------------------
Step "3/3  Signing $SetupName"
Sign-One $SetupPath
$SignedSetup = Join-Path $OutDir $SetupName
Copy-Item $SetupPath $SignedSetup -Force

# --- Verify ------------------------------------------------------------------------------------
Step 'Verifying the three signatures'
$allOk = $true
foreach ($item in @(@('callnfax.exe', $AppExe), @('Uninstall.exe', $UninstallCopy), @($SetupName, $SignedSetup))) {
    $label = $item[0]; $file = $item[1]
    $details = Invoke-Native { & $SignTool verify /pa /tw /v $file } | Out-String
    $verifyOk = ($LASTEXITCODE -eq 0)
    $sig = Get-AuthenticodeSignature -FilePath $file
    $sha256 = $details -match 'Hash of file \(sha256\)'
    $sameCert = $sig.SignerCertificate -and ($sig.SignerCertificate.Thumbprint -eq $Cert.Thumbprint)
    $stamped = [bool]$sig.TimeStamperCertificate
    if ($verifyOk -and $sig.Status -eq 'Valid' -and $sha256 -and $sameCert -and $stamped) {
        Write-Host ("PASS  {0}: valid, SHA-256, signed by {1}, timestamped by {2}" -f $label,
            $sig.SignerCertificate.GetNameInfo('SimpleName', $false),
            $sig.TimeStamperCertificate.GetNameInfo('SimpleName', $false)) -ForegroundColor Green
    } else {
        $allOk = $false
        Write-Host ("FAIL  {0}: status {1}; SHA-256 {2}; our certificate {3}; timestamp {4}" -f $label, $sig.Status,
            $(if ($sha256) { 'yes' } else { 'no' }), $(if ($sameCert) { 'yes' } else { 'no' }), $(if ($stamped) { 'yes' } else { 'no' })) -ForegroundColor Red
    }
}

Remove-Item $helper, $signedProject -ErrorAction SilentlyContinue
Write-Host ''
if ($allOk) {
    Write-Host "Done. Signed installer: $SignedSetup" -ForegroundColor Green
} else {
    Fail 'At least one signature did not verify. Do not hand out this installer; send me the lines above.'
}
