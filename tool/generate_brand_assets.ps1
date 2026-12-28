# Generates BandMole's multi-platform app icons (from the bold high-contrast
# minimalist mascot icon) and splash screen assets (from the dark-stage
# rockstar guitar mole portrait) using .NET System.Drawing.
param(
  [string]$IconSourcePath = 'assets\branding\bandmole_icon_source.png',
  [string]$SplashSourcePath = 'assets\branding\bandmole_mascot_source.png'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$repoRoot = Split-Path -Parent $PSScriptRoot

function Resolve-AssetPath([string]$p) {
  if ([System.IO.Path]::IsPathRooted($p)) { return $p }
  return Join-Path $repoRoot $p
}

$resolvedIcon = Resolve-AssetPath $IconSourcePath
$resolvedSplash = Resolve-AssetPath $SplashSourcePath

if (-not (Test-Path $resolvedIcon)) {
  throw "Master icon image not found: $resolvedIcon"
}
if (-not (Test-Path $resolvedSplash)) {
  throw "Master splash image not found: $resolvedSplash"
}

$stageBg = [System.Drawing.Color]::FromArgb(255, 0x11, 0x14, 0x18) # #111418

function Ensure-ParentDir([string]$filePath) {
  $dir = Split-Path -Parent $filePath
  if ($dir -and -not (Test-Path $dir)) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
  }
}

function Get-AverageCornerColor([System.Drawing.Bitmap]$src) {
  $w = $src.Width - 3
  $h = $src.Height - 3
  $pts = @(@(2, 2), @($w, 2), @(2, $h), @($w, $h))
  $r = 0; $g = 0; $b = 0
  foreach ($pt in $pts) {
    $c = $src.GetPixel($pt[0], $pt[1])
    $r += $c.R; $g += $c.G; $b += $c.B
  }
  return [System.Drawing.Color]::FromArgb(
    255,
    [int][Math]::Round($r / 4.0),
    [int][Math]::Round($g / 4.0),
    [int][Math]::Round($b / 4.0)
  )
}

# Smoothly blends the outer radial edge into the target background color.
function New-BlendedMaster([System.Drawing.Bitmap]$src, [System.Drawing.Color]$edgeBg) {
  $w = $src.Width
  $h = $src.Height
  $dst = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $cx = ($w - 1) / 2.0
  $cy = ($h - 1) / 2.0
  $maxR = [Math]::Min($cx, $cy)
  $innerR = $maxR * 0.84
  $outerR = $maxR * 0.99

  for ($y = 0; $y -lt $h; $y++) {
    $dy = $y - $cy
    for ($x = 0; $x -lt $w; $x++) {
      $dx = $x - $cx
      $r = [Math]::Sqrt($dx * $dx + $dy * $dy)
      $p = $src.GetPixel($x, $y)
      if ($r -le $innerR) {
        $dst.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $p.R, $p.G, $p.B))
      } elseif ($r -ge $outerR) {
        $dst.SetPixel($x, $y, $edgeBg)
      } else {
        $t = ($r - $innerR) / ($outerR - $innerR)
        $t = $t * $t * (3.0 - 2.0 * $t)
        $rr = [int][Math]::Round($p.R * (1.0 - $t) + $edgeBg.R * $t)
        $gg = [int][Math]::Round($p.G * (1.0 - $t) + $edgeBg.G * $t)
        $bb = [int][Math]::Round($p.B * (1.0 - $t) + $edgeBg.B * $t)
        $dst.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $rr, $gg, $bb))
      }
    }
  }
  return $dst
}

function Save-ResizedPng(
  [System.Drawing.Bitmap]$master,
  [string]$relativeOut,
  [int]$size,
  [System.Drawing.Color]$bgColor,
  [double]$scale = 1.0,
  [bool]$opaque = $true,
  [bool]$circularAdaptiveForeground = $false
) {
  $outPath = Join-Path $repoRoot $relativeOut
  Ensure-ParentDir $outPath

  $pixelFormat = if ($opaque) {
    [System.Drawing.Imaging.PixelFormat]::Format24bppRgb
  } else {
    [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
  }
  $bmp = New-Object System.Drawing.Bitmap($size, $size, $pixelFormat)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  try {
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

    $drawSize = [int][Math]::Round($size * $scale)
    $offset = [int][Math]::Floor(($size - $drawSize) / 2.0)

    if ($circularAdaptiveForeground -and -not $opaque) {
      $g.Clear([System.Drawing.Color]::Transparent)
      $path = New-Object System.Drawing.Drawing2D.GraphicsPath
      $path.AddEllipse($offset, $offset, $drawSize, $drawSize)
      $g.SetClip($path)
      $g.DrawImage($master, $offset, $offset, $drawSize, $drawSize)
      $path.Dispose()
    } else {
      $g.Clear($bgColor)
      $g.DrawImage($master, $offset, $offset, $drawSize, $drawSize)
    }

    $bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
  } finally {
    $g.Dispose()
    $bmp.Dispose()
  }
}

# Builds a crisp Windows multi-size .ico using PNG-encoded frames (Vista+/Win10/Win11 standard)
function Save-WindowsIco(
  [System.Drawing.Bitmap]$master,
  [string]$relativeOut,
  [int[]]$sizes,
  [System.Drawing.Color]$bgColor
) {
  $outPath = Join-Path $repoRoot $relativeOut
  Ensure-ParentDir $outPath

  $pngFrames = New-Object System.Collections.ArrayList
  foreach ($s in $sizes) {
    $bmp = New-Object System.Drawing.Bitmap($s, $s, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
      $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
      $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
      $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
      $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
      $g.Clear([System.Drawing.Color]::Transparent)

      # Rounded-square app icon shape for crisp Windows taskbar & desktop appearance
      $radius = [Math]::Max(2.0, $s * 0.20)
      $path = New-Object System.Drawing.Drawing2D.GraphicsPath
      $d = $radius * 2.0
      $path.AddArc(0, 0, $d, $d, 180, 90)
      $path.AddArc($s - $d, 0, $d, $d, 270, 90)
      $path.AddArc($s - $d, $s - $d, $d, $d, 0, 90)
      $path.AddArc(0, $s - $d, $d, $d, 90, 90)
      $path.CloseFigure()
      $g.SetClip($path)

      $g.Clear($bgColor)
      $g.DrawImage($master, 0, 0, $s, $s)
      $path.Dispose()

      $ms = New-Object System.IO.MemoryStream
      $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
      [void]$pngFrames.Add(@{ Size = $s; Bytes = $ms.ToArray() })
      $ms.Dispose()
    } finally {
      $g.Dispose()
      $bmp.Dispose()
    }
  }

  $fs = [System.IO.File]::Create($outPath)
  $bw = New-Object System.IO.BinaryWriter($fs)
  try {
    $bw.Write([uint16]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]$pngFrames.Count)

    $dataOffset = 6 + (16 * $pngFrames.Count)
    foreach ($frame in $pngFrames) {
      $s = [int]$frame.Size
      $bytes = [byte[]]$frame.Bytes
      $dimByte = if ($s -ge 256) { [byte]0 } else { [byte]$s }
      $bw.Write($dimByte)
      $bw.Write($dimByte)
      $bw.Write([byte]0)
      $bw.Write([byte]0)
      $bw.Write([uint16]1)
      $bw.Write([uint16]32)
      $bw.Write([uint32]$bytes.Length)
      $bw.Write([uint32]$dataOffset)
      $dataOffset += $bytes.Length
    }
    foreach ($frame in $pngFrames) {
      $bw.Write([byte[]]$frame.Bytes)
    }
  } finally {
    $bw.Dispose()
    $fs.Dispose()
  }
}

Write-Output "Loading icon master from $resolvedIcon..."
$rawIcon = [System.Drawing.Bitmap]::FromFile($resolvedIcon)
$iconBg = Get-AverageCornerColor $rawIcon
Write-Output ("Detected icon edge color: #{0:X2}{1:X2}{2:X2}" -f $iconBg.R, $iconBg.G, $iconBg.B)
$iconMaster = New-BlendedMaster $rawIcon $iconBg
$rawIcon.Dispose()

Write-Output "Loading splash master from $resolvedSplash..."
$rawSplash = [System.Drawing.Bitmap]::FromFile($resolvedSplash)
$splashMaster = New-BlendedMaster $rawSplash $stageBg
$rawSplash.Dispose()

try {
  # 1. Flutter bundled assets (distinct high-contrast icon vs dark-stage splash)
  Save-ResizedPng $iconMaster 'assets\branding\bandmole_icon.png' 512 $iconBg 1.0 $false $false
  Save-ResizedPng $splashMaster 'assets\branding\bandmole_splash.png' 640 $stageBg 0.96 $false $false

  # 2. Windows multi-resolution icon
  Save-WindowsIco $iconMaster 'windows\runner\resources\app_icon.ico' @(16, 24, 32, 48, 64, 128, 256) $iconBg

  # 3. Android launcher icons (legacy + adaptive foreground) & dark-stage launch splash
  $androidLauncher = @{
    'android\app\src\main\res\mipmap-mdpi\ic_launcher.png'    = 48
    'android\app\src\main\res\mipmap-hdpi\ic_launcher.png'    = 72
    'android\app\src\main\res\mipmap-xhdpi\ic_launcher.png'   = 96
    'android\app\src\main\res\mipmap-xxhdpi\ic_launcher.png'  = 144
    'android\app\src\main\res\mipmap-xxxhdpi\ic_launcher.png' = 192
  }
  foreach ($kv in $androidLauncher.GetEnumerator()) {
    Save-ResizedPng $iconMaster $kv.Key $kv.Value $iconBg 1.0 $false $false
  }

  $androidAdaptiveFg = @{
    'android\app\src\main\res\mipmap-mdpi\ic_launcher_foreground.png'    = 108
    'android\app\src\main\res\mipmap-hdpi\ic_launcher_foreground.png'    = 162
    'android\app\src\main\res\mipmap-xhdpi\ic_launcher_foreground.png'   = 216
    'android\app\src\main\res\mipmap-xxhdpi\ic_launcher_foreground.png'  = 324
    'android\app\src\main\res\mipmap-xxxhdpi\ic_launcher_foreground.png' = 432
  }
  foreach ($kv in $androidAdaptiveFg.GetEnumerator()) {
    Save-ResizedPng $iconMaster $kv.Key $kv.Value $iconBg 0.72 $false $true
  }

  $androidSplash = @{
    'android\app\src\main\res\drawable-mdpi\launch_image.png'    = 192
    'android\app\src\main\res\drawable-hdpi\launch_image.png'    = 288
    'android\app\src\main\res\drawable-xhdpi\launch_image.png'   = 384
    'android\app\src\main\res\drawable-xxhdpi\launch_image.png'  = 576
    'android\app\src\main\res\drawable-xxxhdpi\launch_image.png' = 768
  }
  foreach ($kv in $androidSplash.GetEnumerator()) {
    Save-ResizedPng $splashMaster $kv.Key $kv.Value $stageBg 0.94 $false $false
  }

  # 4. Web icons, favicon & dark-stage splash hero
  Save-ResizedPng $iconMaster 'web\favicon.png' 64 $iconBg 1.0 $false $false
  Save-ResizedPng $iconMaster 'web\icons\Icon-192.png' 192 $iconBg 1.0 $false $false
  Save-ResizedPng $iconMaster 'web\icons\Icon-512.png' 512 $iconBg 1.0 $false $false
  Save-ResizedPng $iconMaster 'web\icons\Icon-maskable-192.png' 192 $iconBg 0.80 $true $false
  Save-ResizedPng $iconMaster 'web\icons\Icon-maskable-512.png' 512 $iconBg 0.80 $true $false
  Save-ResizedPng $splashMaster 'web\icons\splash-hero.png' 360 $stageBg 0.96 $false $false

  # 5. Linux desktop icon
  Save-ResizedPng $iconMaster 'linux\runner\resources\bandmole.png' 256 $iconBg 1.0 $false $false

  # 6. macOS AppIcon set
  foreach ($s in @(16, 32, 64, 128, 256, 512, 1024)) {
    Save-ResizedPng $iconMaster "macos\Runner\Assets.xcassets\AppIcon.appiconset\app_icon_$s.png" $s $iconBg 1.0 $false $false
  }

  # 7. iOS AppIcon set (strictly opaque RGB as required by Apple App Store)
  $iosIcons = @{
    'Icon-App-20x20@1x.png'     = 20
    'Icon-App-20x20@2x.png'     = 40
    'Icon-App-20x20@3x.png'     = 60
    'Icon-App-29x29@1x.png'     = 29
    'Icon-App-29x29@2x.png'     = 58
    'Icon-App-29x29@3x.png'     = 87
    'Icon-App-40x40@1x.png'     = 40
    'Icon-App-40x40@2x.png'     = 80
    'Icon-App-40x40@3x.png'     = 120
    'Icon-App-60x60@2x.png'     = 120
    'Icon-App-60x60@3x.png'     = 180
    'Icon-App-76x76@1x.png'     = 76
    'Icon-App-76x76@2x.png'     = 152
    'Icon-App-83.5x83.5@2x.png' = 167
    'Icon-App-1024x1024@1x.png' = 1024
  }
  foreach ($kv in $iosIcons.GetEnumerator()) {
    Save-ResizedPng $iconMaster "ios\Runner\Assets.xcassets\AppIcon.appiconset\$($kv.Key)" $kv.Value $iconBg 1.0 $true $false
  }

  # 8. iOS LaunchImage set (dark-stage splash hero)
  Save-ResizedPng $splashMaster 'ios\Runner\Assets.xcassets\LaunchImage.imageset\LaunchImage.png' 220 $stageBg 0.94 $false $false
  Save-ResizedPng $splashMaster 'ios\Runner\Assets.xcassets\LaunchImage.imageset\LaunchImage@2x.png' 440 $stageBg 0.94 $false $false
  Save-ResizedPng $splashMaster 'ios\Runner\Assets.xcassets\LaunchImage.imageset\LaunchImage@3x.png' 660 $stageBg 0.94 $false $false

  Write-Output 'Successfully generated high-contrast BandMole app icons and dark-stage splash assets!'
} finally {
  $iconMaster.Dispose()
  $splashMaster.Dispose()
}
