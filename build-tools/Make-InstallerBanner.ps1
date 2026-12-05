# Make-InstallerBanner.ps1 - builds the NSIS installer header bitmap from the CallnFax brand kit.
# Output: cmake\install\windows\nsis_banner.bmp, 600x228 24-bit BMP (exactly 4x the 150x57 NSIS header slot,
# so it is shrunk without distortion). White background (the header is a light surface):
# flat icon on the left, navy wordmark on the right. The kit artwork is only scaled, never redrawn or recoloured.
#     powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Make-InstallerBanner.ps1

param([string]$Kit = 'C:\src\callnfax-brand', [string]$Out = "$PSScriptRoot\..\cmake\install\windows\nsis_banner.bmp")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$W = 600; $H = 228; $margin = 16; $gap = 20
$icon = [System.Drawing.Image]::FromFile("$Kit\CallnFax-icon-1024.png")
$word = [System.Drawing.Image]::FromFile("$Kit\CallnFax-wordmark-navy.png")

$bmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
$g.Clear([System.Drawing.Color]::White)

$iconSize = $H - 2 * $margin
$g.DrawImage($icon, $margin, $margin, $iconSize, $iconSize)

$wordW = $W - $margin - $iconSize - $gap - $margin
$wordH = [int][Math]::Round($wordW * $word.Height / $word.Width)
$g.DrawImage($word, ($margin + $iconSize + $gap), [int](($H - $wordH) / 2), $wordW, $wordH)

$g.Dispose()
$full = [System.IO.Path]::GetFullPath($Out)
$bmp.Save($full, [System.Drawing.Imaging.ImageFormat]::Bmp)
$bmp.Dispose(); $icon.Dispose(); $word.Dispose()
Write-Host "Wrote $full ($W x $H, 24-bit)"
