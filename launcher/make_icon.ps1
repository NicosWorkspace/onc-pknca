# Regenerates launcher/onc-pknca.ico (256/48/32/16 px, PNG-compressed entries). Windows only.
#   powershell -ExecutionPolicy Bypass -File launcher\make_icon.ps1
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$out = Join-Path $PSScriptRoot "onc-pknca.ico"

function New-IconPng([int]$size) {
  $bmp = New-Object System.Drawing.Bitmap $size, $size
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = "AntiAlias"; $g.TextRenderingHint = "AntiAliasGridFit"
  $g.Clear([System.Drawing.Color]::Transparent)
  $r = [int]($size * 0.18); $d = 2 * $r; $w = $size - 1
  $path = New-Object System.Drawing.Drawing2D.GraphicsPath
  $path.AddArc(0, 0, $d, $d, 180, 90); $path.AddArc($w - $d, 0, $d, $d, 270, 90)
  $path.AddArc($w - $d, $w - $d, $d, $d, 0, 90); $path.AddArc(0, $w - $d, $d, $d, 90, 90); $path.CloseFigure()
  $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 18, 74, 128))), $path)
  # decay curve
  if ($size -ge 32) {
    $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 255, 176, 59)), ([single]($size * 0.06))
    $pts = for ($i = 0; $i -le 24; $i++) {
      $x = $size * (0.14 + 0.72 * $i / 24); $y = $size * (0.86 - 0.5 * [math]::Exp(-3.2 * $i / 24))
      New-Object System.Drawing.PointF ([single]$x), ([single]$y)
    }
    $g.DrawCurve($pen, [System.Drawing.PointF[]]$pts)
  }
  $font = New-Object System.Drawing.Font "Segoe UI", ([single]($size * 0.34)), ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
  $fmt = New-Object System.Drawing.StringFormat; $fmt.Alignment = "Center"; $fmt.LineAlignment = "Center"
  $rect = New-Object System.Drawing.RectangleF 0, ([single]($size * -0.12)), $size, $size
  if ($size -lt 32) { $rect = New-Object System.Drawing.RectangleF 0, 0, $size, $size }
  $g.DrawString("PK", $font, [System.Drawing.Brushes]::White, $rect, $fmt)
  $g.Dispose()
  $ms = New-Object System.IO.MemoryStream
  $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  , $ms.ToArray()
}

$sizes = 256, 48, 32, 16
$images = foreach ($s in $sizes) { , (New-IconPng $s) }
$fs = [System.IO.File]::Create($out); $bw = New-Object System.IO.BinaryWriter $fs
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
  $s = $sizes[$i]; $len = $images[$i].Length
  $bw.Write([byte]($s % 256)); $bw.Write([byte]($s % 256)); $bw.Write([byte]0); $bw.Write([byte]0)
  $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$len); $bw.Write([uint32]$offset)
  $offset += $len
}
foreach ($img in $images) { $bw.Write($img) }
$bw.Close()
"Wrote $out"
