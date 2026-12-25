# The icon by the clock in some outfits, at its real size and larger. Needs Windows PowerShell with -STA, for WPF.
param([string]$Exe, [string]$Out)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing, System.Windows.Forms
$app = [Reflection.Assembly]::LoadFrom((Resolve-Path $Exe))
$any = [Reflection.BindingFlags]'Public,NonPublic,Static,Instance'
$settings = [Activator]::CreateInstance($app.GetType('AmysTab.Settings'), $true)
$closet = $settings.GetType().GetField('Closet').GetValue($settings)
'Holidays', 'Nights' | ForEach-Object { $closet.GetType().GetField($_).SetValue($closet, $false) }
$make = $app.GetType('AmysTab.Program').GetMethod('TrayIcon', $any)
$chosen = $closet.GetType().GetField('Chosen').GetValue($closet)
$pet = $settings.GetType().GetProperty('Pet', $any); $kinds = [Enum]::GetValues($app.GetType('AmysTab.Core.Pet'))
$outfits = '', 'strawberry,strawberrysuit', 'chef', 'nonla,shades', 'wizard,cape,balloons'
$sheet = New-Object System.Drawing.Bitmap 700, 1140
$g = [System.Drawing.Graphics]::FromImage($sheet)
$g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'
$g.Clear([System.Drawing.Color]::FromArgb(238, 238, 238)); $g.FillRectangle([System.Drawing.Brushes]::Black, 0, 570, 700, 570)
$seen = 0
foreach ($kind in 0, 1, 2, 3, 4) {
  $pet.SetValue($settings, $kinds[$kind])
  for ($i = 0; $i -lt $outfits.Count; $i++) {
    $chosen[1] = $outfits[$i]
    $icon = $make.Invoke($null, @(, $settings)).ToBitmap()
    $colors = @{}
    for ($x = 0; $x -lt $icon.Width; $x++) { for ($y = 0; $y -lt $icon.Height; $y++) { $p = $icon.GetPixel($x, $y); if ($p.A -gt 200) { $colors[$p.ToArgb()] = 1 } } }
    if ($colors.Count -gt 20 -and $icon.GetPixel(0, 0).A -lt 100) { $seen++ }
    foreach ($top in 0, 570) { $at = 10 + $i * 138; $g.DrawImage($icon, $at, $top + 10 + 110 * $kind, 96, 96); $g.DrawImage($icon, $at + 104, $top + 10 + 110 * $kind, $icon.Width, $icon.Height) }
  }
}
$sheet.Save("$Out/40-icons.png")
$pet.SetValue($settings, $kinds[4])
$chosen[0] = 'nightcap,pajama'; $chosen[1] = 'strawberry,strawberrysuit,balloons'
$names = $closet.GetType().GetField('Names').GetValue($closet); $names[0] = 'Bong'; $names[1] = 'Mochi'
$cards = $app.GetType('AmysTab.PetCard')
$scenes = $app.GetType('AmysTab.Core.CardScenes').GetProperty('Shared').GetValue($null).Scenes
for ($i = 0; $i -lt $scenes.Count; $i++) { $cards.GetMethod('Save', $any).Invoke($null, @($cards.GetMethod('Draw', $any).Invoke($null, @($closet, $scenes[$i])), [string]"$Out/41-card$i.png")) }
$weak = [Activator]::CreateInstance($app.GetType('AmysTab.PuppyView'), @($false, $false))
$weak.Wear([string[]]@(), $null, ''); $weak.Show([Enum]::Parse($app.GetType('AmysTab.Core.Mood'), 'Weak'))
$weak.Measure((New-Object System.Windows.Size 150, 178)); $weak.Arrange((New-Object System.Windows.Rect 0, 0, 150, 178)); $weak.UpdateLayout()
$picture = New-Object System.Windows.Media.Imaging.RenderTargetBitmap 450, 534, 288, 288, ([System.Windows.Media.PixelFormats]::Pbgra32)
$picture.Render($weak); $cards.GetMethod('Save', $any).Invoke($null, @($picture.PSObject.BaseObject, [string]"$Out/42-weak.png"))
"$seen"
if ($seen -ne 25) { exit 1 }
