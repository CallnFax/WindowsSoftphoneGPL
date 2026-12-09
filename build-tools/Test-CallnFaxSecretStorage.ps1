# CallnFax test helper: confirm where the CallnFax app password is (and is not) stored.
# Asks for the app password (hidden as you type), then reports only "found" / "not found":
#   - in Windows Credential Manager (target "CallnFax/callnfax.com"): expected FOUND
#   - in every file of the CallnFax profile folder (settings, gate record, logs, databases): expected NOT FOUND
# The password is never printed or saved.
# Usage: powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Test-CallnFaxSecretStorage.ps1
$ErrorActionPreference = 'Stop'

Add-Type -Namespace CallnFax -Name CredRead -MemberDefinition @'
[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
public struct CREDENTIAL {
    public int Flags; public int Type; public string TargetName; public string Comment;
    public long LastWritten; public int CredentialBlobSize; public IntPtr CredentialBlob;
    public int Persist; public int AttributeCount; public IntPtr Attributes;
    public string TargetAlias; public string UserName;
}
[DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
public static extern bool CredReadW(string target, int type, int flags, out IntPtr credential);
[DllImport("advapi32.dll")]
public static extern void CredFree(IntPtr buffer);
public static string ReadSecret(string target, out string user) {
    IntPtr p; user = null;
    if (!CredReadW(target, 1, 0, out p)) return null;
    try {
        CREDENTIAL c = (CREDENTIAL)Marshal.PtrToStructure(p, typeof(CREDENTIAL));
        user = c.UserName;
        byte[] b = new byte[c.CredentialBlobSize];
        if (c.CredentialBlobSize > 0) Marshal.Copy(c.CredentialBlob, b, 0, c.CredentialBlobSize);
        return System.Text.Encoding.UTF8.GetString(b);
    } finally { CredFree(p); }
}
'@

$secure = Read-Host -AsSecureString 'Type your CallnFax app password (it will not be shown)'
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
    $password = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
}
if ([string]::IsNullOrEmpty($password)) { Write-Host 'Nothing typed.'; exit 1 }

$user = $null
$stored = [CallnFax.CredRead]::ReadSecret('CallnFax/callnfax.com', [ref]$user)
if ($null -eq $stored) {
    Write-Host 'Windows Credential Manager: NO CallnFax entry.' -ForegroundColor Yellow
} elseif ($stored -ceq $password) {
    Write-Host "Windows Credential Manager: FOUND (entry 'CallnFax/callnfax.com', username '$user', password matches)." -ForegroundColor Green
} else {
    Write-Host "Windows Credential Manager: entry found for '$user', but it holds a different password." -ForegroundColor Yellow
}
$stored = $null

$folder = Join-Path $env:LOCALAPPDATA 'callnfax'
$patterns = @(
    [Text.Encoding]::UTF8.GetBytes($password),
    [Text.Encoding]::Unicode.GetBytes($password)
)
$hits = 0; $checked = 0
Get-ChildItem $folder -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object {
    $checked++
    $bytes = [IO.File]::ReadAllBytes($_.FullName)
    $text = [Text.Encoding]::GetEncoding(28591).GetString($bytes)  # byte-for-byte view of the file
    foreach ($p in $patterns) {
        if ($text.Contains([Text.Encoding]::GetEncoding(28591).GetString($p))) {
            Write-Host "FOUND in $($_.FullName)" -ForegroundColor Red
            $hits++
            break
        }
    }
}
$password = $null
if ($hits -eq 0) {
    Write-Host "Profile folder: NOT FOUND in any of $checked files ($folder)." -ForegroundColor Green
} else {
    Write-Host "Profile folder: found in $hits file(s). Please tell Claude (do not send the password)." -ForegroundColor Red
}
