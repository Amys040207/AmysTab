# The icon by the clock in some outfits, at its real size and larger. Needs Windows PowerShell with -STA, for WPF.
param([string]$Exe, [string]$Out)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing, System.Windows.Forms
$app = [Reflection.Assembly]::LoadFrom((Resolve-Path $Exe))
$any = [Reflection.BindingFlags]'Public,NonPublic,Static,Instance'
$settings = [Activator]::CreateInstance($app.GetType('AmysTab.Settings'), $true)
$closet = $settings.GetType().GetField('Closet').GetValue($settings)
$closet.GetType().GetField('Holidays').SetValue($closet, $false)
$make = $app.GetType('AmysTab.Program').GetMethod('TrayIcon', $any)
$chosen = $closet.GetType().GetField('Chosen').GetValue($closet)
$isCat = $settings.GetType().GetProperty('IsCat', $any)
$outfits = '', 'strawberry,strawberrysuit', 'chef', 'nonla,shades', 'wizard,cape,balloons'
$sheet = New-Object System.Drawing.Bitmap 700, 480
$g = [System.Drawing.Graphics]::FromImage($sheet)
$g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'
$g.Clear([System.Drawing.Color]::FromArgb(238, 238, 238)); $g.FillRectangle([System.Drawing.Brushes]::Black, 0, 240, 700, 240)
$seen = 0
foreach ($cat in $false, $true) {
  $isCat.SetValue($settings, $cat)
  for ($i = 0; $i -lt $outfits.Count; $i++) {
    $chosen[1] = $outfits[$i]
    $icon = $make.Invoke($null, @(, $settings)).ToBitmap()
    $colors = @{}
    for ($x = 0; $x -lt $icon.Width; $x++) { for ($y = 0; $y -lt $icon.Height; $y++) { $p = $icon.GetPixel($x, $y); if ($p.A -gt 200) { $colors[$p.ToArgb()] = 1 } } }
    if ($colors.Count -gt 20 -and $icon.GetPixel(0, 0).A -lt 100) { $seen++ }
    foreach ($top in 0, 240) { $at = 10 + $i * 138; $g.DrawImage($icon, $at, $top + 10 + 110 * [int]$cat, 96, 96); $g.DrawImage($icon, $at + 104, $top + 10 + 110 * [int]$cat, $icon.Width, $icon.Height) }
  }
}
$sheet.Save("$Out/40-icons.png")
"$seen"
if ($seen -ne 10) { exit 1 }
