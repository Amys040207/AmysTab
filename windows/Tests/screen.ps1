# Drives the real app with real keys and clicks, and takes a picture of each step. -Second runs the second half, on a machine of its own. Fails when a window isn't where it should be.
param([string]$Exe, [string]$Out, [string]$Old, [switch]$Second)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class W {
  public struct R { public int L, T, Ri, B; }
  delegate bool E(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(E e, IntPtr l);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out R r, int n);
  [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, uint d, UIntPtr e);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr window);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr window, int how);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  static string Text(IntPtr h) { var s = new StringBuilder(300); GetWindowText(h, s, 300); return s.ToString(); }
  public static string Front() { return Text(GetForegroundWindow()); }
  [DllImport("user32.dll")] public static extern int GetSystemMetrics(int what);
  // the biggest visible window of the process: its left, top, right, bottom
  public static int[] Of(int pid, string title) {
    int[] best = null; long area = 0;
    EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p != pid || !IsWindowVisible(h) || !string.IsNullOrEmpty(title) && Text(h) != title) return true;
      R r; if (DwmGetWindowAttribute(h, 9, out r, 16) != 0) GetWindowRect(h, out r); long a = (long)(r.Ri - r.L) * (r.B - r.T); if (a > area && r.L > -10000) { area = a; best = new[] { r.L, r.T, r.Ri, r.B }; } return true; }, IntPtr.Zero);
    return best; }
}
'@
[void][W]::SetProcessDPIAware()
New-Item -ItemType Directory -Force $Out | Out-Null
$failed = 0
function Check($name, $ok, $detail) { if ($ok) { "ok    $name" } else { "WRONG $name  $detail"; $script:failed++ } }
function Shot($name) {
  $b = @{ Width = [W]::GetSystemMetrics(0); Height = [W]::GetSystemMetrics(1) }
  $i = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($i); $g.CopyFromScreen(0, 0, 0, 0, $i.Size); $i.Save("$Out/$name.png"); $g.Dispose(); $i.Dispose()
}
function Down($k) { [W]::keybd_event($k, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 40 }
function Up($k) { [W]::keybd_event($k, 0, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 40 }
function Tap($k) { Down $k; Up $k }
function Click($x, $y) { [void][W]::SetCursorPos($x, $y); Start-Sleep -Milliseconds 120; [W]::mouse_event(1, 1, 0, 0, [UIntPtr]::Zero); [W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); [W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 350 }
$win = 0x5B; $tab = 9; $esc = 27; $enter = 13; $right = 0x27

function Letters($text) { foreach ($c in $text.ToUpper().ToCharArray()) { $sign = '*+,-'.IndexOf($c); Tap $(if ($sign -ge 0) { 0x6A + $sign } else { [byte][char]$c }) } }
function OpenSearch($text) { Down $win; Tap $tab; Start-Sleep -Milliseconds 300; Tap 0x46; Start-Sleep -Milliseconds 300; Up $win; Start-Sleep -Milliseconds 300; Letters $text }

# scratch windows, each its own process
$scratch = Join-Path $env:TEMP 'scratch.exe'
Add-Type -OutputType WindowsApplication -OutputAssembly $scratch -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System.Drawing; using System.Windows.Forms;
static class P { static void Main(string[] a) { var f = new Form { Text = a[0], BackColor = Color.FromName(a[1]), StartPosition = FormStartPosition.Manual }; f.SetBounds(int.Parse(a[2]), 80, 420, 300); Application.Run(f); } }
'@
$forms = @()
foreach ($f in @(@('Mot', 'HotPink', 40), @('Hai', 'MediumTurquoise', 160), @('Ba', 'Orange', 280))) {
  $forms += Start-Process $scratch -PassThru -ArgumentList $f
  Start-Sleep -Milliseconds 1200
}
$installed = "$env:LOCALAPPDATA\Programs\AmysTab\AmysTab.exe"
$run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$listed = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\AmysTab'
$link = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\AmysTab.lnk"
$log = "$env:LOCALAPPDATA\AmysTab\log.txt"
function At($x, $y) { if (-not $s) { if (Test-Path $log) { Get-Content $log -Raw | Out-Host }; throw 'no settings window' }; Click ($s[0] + $x) ($s[1] + $y) }
# an older version finds the one on GitHub by itself, and a click on the notice installs it
if ($Old) {
  # how a download looks in its folder
  $folder = Join-Path $env:TEMP 'downloads'; New-Item -ItemType Directory -Force $folder | Out-Null
  Copy-Item $Exe "$folder\AmysTab-Windows.exe"
  Set-Content "$folder\AmysTab-Windows.exe" -Stream Zone.Identifier "[ZoneTransfer]`r`nZoneId=3"
  Invoke-WebRequest 'https://github.com/Amys040207/AmysTab/releases/latest/download/AmysTab-Windows.exe' -OutFile "$folder\Published.exe" -UseBasicParsing
  Start-Process explorer.exe $folder; Start-Sleep -Seconds 5; Shot '19-downloads'
  Start-Process $Old; Start-Sleep -Seconds 4
  Check 'the old version runs' ((Get-Item $installed).VersionInfo.FileVersion -like '1.0.0*') (Get-Item $installed).VersionInfo.FileVersion
  Start-Sleep -Seconds 24
  $app = @(Get-Process AmysTab)[0]; $before = $app.Id
  $s = [W]::Of($app.Id, 'AmysTab'); Shot '16-update-notice'
  Check 'the notice alone changes nothing' ((Get-Item $installed).VersionInfo.FileVersion -like '1.0.0*') ''
  At 775 83
  for ($i = 0; $i -lt 40 -and (Get-Item $installed -ErrorAction SilentlyContinue).VersionInfo.FileVersion -like '1.0.0*'; $i++) { if ($i -eq 1) { Shot '17-updating' }; Start-Sleep -Milliseconds 400 }
  Start-Sleep -Seconds 5; Shot '18-updated'
  $app = @(Get-Process AmysTab -ErrorAction SilentlyContinue)
  Check 'one click updates the app and starts it again' ($app.Count -eq 1 -and $app[0].Id -ne $before -and (Get-Item $installed).VersionInfo.FileVersion -notlike '1.0.0*') (Get-Item $installed).VersionInfo.FileVersion
  Check 'the update logged nothing' (-not (Test-Path $log)) $(if (Test-Path $log) { Get-Content $log -Raw })
  $forms + $app | Stop-Process -Force
  exit $failed
}

Start-Process $Exe; Start-Sleep -Seconds 6
$app = @(Get-Process AmysTab)[0]
$file = "$env:APPDATA\AmysTab\settings.txt"
if (-not $Second) {
$s = [W]::Of($app.Id, 'AmysTab'); At 100 291; Shot '01b-updates'; At 750 172; Start-Sleep -Seconds 3; Shot '01c-checked'; At 100 168
Check 'the download installs itself' ($app.Path -eq $installed) $app.Path
Check 'it starts with Windows' ((Get-ItemProperty $run).AmysTab -like "*$installed*--hidden") (Get-ItemProperty $run).AmysTab
Check 'it is in the Start menu and among the installed apps' ((Test-Path $link) -and (Test-Path $listed)) ''
Shot '01-settings'
Check 'settings open on the first start' ([W]::Of($app.Id, $null) -ne $null) ''
# every control of the settings window, by mouse: each click must reach the settings file
$s = [W]::Of($app.Id, 'AmysTab')
function At($x, $y) { if (-not $s) { if (Test-Path $log) { Get-Content $log -Raw | Out-Host }; throw 'no settings window' }; Click ($s[0] + $x) ($s[1] + $y) }
function Press($x, $y, $line) { At $x $y; $now = if (Test-Path $file) { @(Get-Content $file) } else { @() }; Check "click sets $line" ($now -contains $line) ($now -join ' ') }
At 760 172; Down 0xA2; Tap 0x20; Up 0xA2; Start-Sleep -Milliseconds 400
Check 'a key can be recorded' ((Test-Path $file) -and (@(Get-Content $file) -contains 'key.Open=2:32')) ''
At 760 172; Down $win; Tap $tab; Up $win; Start-Sleep -Milliseconds 400
Check 'and Win+Tab recorded back' (@(Get-Content $file) -contains 'key.Open=8:9') ''
Shot '01b-keys'
At 70 127; Start-Sleep -Milliseconds 300; Shot '01c-look'
Press 545 184 'style=Icons'; Press 741 184 'style=Titles'; Press 351 184 'style=Thumbnails'
Press 626 306 'size=Small'; Press 680 306 'size=Medium'; Press 732 306 'size=Large'; Shot '01d-large'; Press 798 306 'size=Auto'
Press 710 425 'colors=Puppy'; Press 672 425 'colors=Standard'; Press 784 425 'colors=Midnight'; Press 747 425 'colors=Pastel'; Press 820 425 'colors=Flowing'
Press 672 377 'appearance=Light'; Press 724 377 'appearance=Dark'; Shot '01e-dark'; Press 793 377 'appearance=System'
Press 815 475 'puppies=0'; Press 815 475 'puppies=1'
Press 815 544 'preview=0'; Press 815 544 'preview=1'
Press 815 593 'groups=0'; Press 815 593 'groups=1'
At 100 332; Start-Sleep -Milliseconds 400; Shot '01f-puppies'
Press 330 119 'pet=cat'; Start-Sleep -Milliseconds 500; Shot '01g-cats'; Press 262 119 'pet=dog'; Press 445 119 'pet=seal'; Start-Sleep -Milliseconds 500; Shot '01h-seals'; Press 535 119 'pet=rabbit'; Start-Sleep -Milliseconds 500; Shot '01i-rabbits'; Press 630 119 'pet=hamster'; Start-Sleep -Milliseconds 500; Shot '01j-hamsters'; Press 330 119 'pet=cat'
$settings = Get-Process -Id $app.Id
[void]$settings.CloseMainWindow(); Start-Sleep -Seconds 1

Down $win; $clock = [Diagnostics.Stopwatch]::StartNew(); Tap $tab
while (-not [W]::Of($app.Id, 'AmysTab') -and $clock.ElapsedMilliseconds -lt 4000) { Start-Sleep -Milliseconds 15 }
"      the first opening took $($clock.ElapsedMilliseconds) ms"
Start-Sleep -Milliseconds 600; Shot '02-switcher'
$panel = [W]::Of($app.Id, 'AmysTab')
Check 'Win+Tab opens the switcher' ($panel -ne $null) ''
$was = [W]::Front()
Tap $tab; Start-Sleep -Milliseconds 500; Shot '03-next'
Up $win; Start-Sleep -Milliseconds 900; Shot '04-released'
Check 'letting go changes the window' ([W]::Front() -ne $was) "still $was"
Check 'letting go closes the switcher' ([W]::Of($app.Id, 'AmysTab') -eq $null) ''

Down $win; Tap $tab; Start-Sleep -Milliseconds 300; Tap 0x46; Start-Sleep -Milliseconds 300
# the opening key is still down while typing
Tap 0x48; Tap 0x41; Tap 0x49; Up $win; Start-Sleep -Milliseconds 700; Shot '05-search'
Tap $enter; Start-Sleep -Milliseconds 900
Check 'search finds the window' ([W]::Front() -eq 'Hai') ([W]::Front())

# drag the first tile over the last one: it stays there, and letting the key go changes nothing
Down $win; Tap $tab; Start-Sleep -Milliseconds 700; Shot '05a-before-drag'
$p = [W]::Of($app.Id, 'AmysTab')
[void][W]::SetCursorPos($p[0] + 90, $p[1] + 130); Start-Sleep -Milliseconds 200
[W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
for ($i = 1; $i -le 12; $i++) { [void][W]::SetCursorPos([int]($p[0] + 90 + ($p[2] - $p[0] - 180) * $i / 12), $p[1] + 130 + $i); Start-Sleep -Milliseconds 50; if ($i -eq 7) { Shot '05b-dragging' } }
Shot '05c-over-last'
[void][W]::SetCursorPos([int]($p[0] + 90), $p[1] + 140); Start-Sleep -Milliseconds 15; [W]::mouse_event(1, 1, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 70; Shot '05c1-gliding'
Start-Sleep -Milliseconds 400; [void][W]::SetCursorPos($p[2] - 90, $p[1] + 142); [W]::mouse_event(1, 1, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 400
[W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 300
Up $win; Start-Sleep -Milliseconds 400; Shot '05d-dropped'
Check 'dragging a tile keeps the switcher open' ([W]::Of($app.Id, 'AmysTab') -ne $null) ''
Check 'and brings no window in front' ([W]::Front() -eq 'Hai') ([W]::Front())
Tap $esc; Start-Sleep -Milliseconds 300
Down $win; Tap $tab; Start-Sleep -Milliseconds 700; Shot '05e-again'; Tap $esc; Up $win; Start-Sleep -Milliseconds 300

# a click between the tiles keeps the switcher open; cycling with the keys again chooses as usual
Down $win; Tap $tab; Start-Sleep -Milliseconds 700
$p = [W]::Of($app.Id, 'AmysTab'); Click ($p[0] + 9) ($p[3] - 9); Shot '05f-click-between'
Up $win; Start-Sleep -Milliseconds 500; Shot '05g-kept'
Check 'a click between the tiles keeps the switcher open' ([W]::Of($app.Id, 'AmysTab') -ne $null) ''
Check 'and stays on the same window' ([W]::Front() -eq 'Hai') ([W]::Front())
Down $win; Tap $tab; Up $win; Start-Sleep -Milliseconds 700
Check 'cycling again and letting go chooses' ([W]::Of($app.Id, 'AmysTab') -eq $null -and [W]::Front() -ne 'Hai') ([W]::Front())
Down $win; Tap $tab; Start-Sleep -Milliseconds 400; Up $win; Start-Sleep -Milliseconds 700

# a tile dragged out of the switcher closes its window; back inside it closes nothing
$extra = Start-Process $scratch -PassThru -ArgumentList 'Bon', 'MediumPurple', 400; Start-Sleep -Milliseconds 1500
Down $win; Tap $tab; Start-Sleep -Milliseconds 700
$p = [W]::Of($app.Id, 'AmysTab'); $x = $p[0] + 90
function Slide($from, $to) { for ($i = 1; $i -le 8; $i++) { [void][W]::SetCursorPos($x, [int]($from + ($to - $from) * $i / 8)); [W]::mouse_event(1, 1, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 40 } }
[void][W]::SetCursorPos($x, $p[1] + 130); Start-Sleep -Milliseconds 200; [W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
Slide ($p[1] + 130) ($p[1] - 60); Slide ($p[1] - 60) ($p[1] + 130)
[W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 700; Shot '05h-back-inside'
Check 'a tile taken out and back closes nothing' (-not $extra.HasExited) ''
[W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Slide ($p[1] + 130) ($p[1] - 60); Start-Sleep -Milliseconds 200; Shot '05i-outside'
[W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 1500; Up $win; Start-Sleep -Milliseconds 300; Shot '05j-closed'
Check 'a tile dropped outside closes its window' $extra.HasExited ''
Check 'and only that one' (@($forms | Where-Object { $_.HasExited }).Count -eq 0) ''
Check 'and the switcher stays open' ([W]::Of($app.Id, 'AmysTab') -ne $null) ''
Tap $esc; Start-Sleep -Milliseconds 500

# from one window to the next, the window in front must not flash between their previews
$dot = New-Object System.Drawing.Bitmap 1, 1; $pen = [System.Drawing.Graphics]::FromImage($dot)
function Color { $pen.CopyFromScreen(400, 120, 0, 0, $dot.Size); $dot.GetPixel(0, 0).Name }
$front = Color; Down $win; Tap $tab; Start-Sleep -Milliseconds 700
for ($step = 1; $step -le 3; $step++) {
  $from = Color; [W]::keybd_event($tab, 0, 0, [UIntPtr]::Zero); [W]::keybd_event($tab, 0, 2, [UIntPtr]::Zero)
  $seen = @(); $clock = [Diagnostics.Stopwatch]::StartNew(); while ($clock.ElapsedMilliseconds -lt 600) { $seen += Color }
  $to = $seen[-1]; $others = @($seen | Where-Object { $_ -ne $from -and $_ -ne $to })
  Check "preview $step goes straight to the next" ($others.Count -eq 0 -and $seen.Count -gt 20) "front $front, $from to ${to}: $($others -join ' ')"
  "      front $front, $from to $to, $($seen.Count) looks"
}
Shot '05k-preview'; Tap $esc; Up $win; Start-Sleep -Milliseconds 400

# group: the picks go by keyboard, the layout by mouse
Down $win; Tap $tab; Start-Sleep -Milliseconds 300; Tap 0x47; Up $win; Start-Sleep -Milliseconds 700; Shot '06-group'
Check 'the switcher stays open while grouping' ([W]::Of($app.Id, 'AmysTab') -ne $null) ''
Tap $enter; Start-Sleep -Milliseconds 300; Shot '07-picked'
Tap $right; Tap $enter; Start-Sleep -Milliseconds 1500; Shot '08-arranged'
$area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$placed = @($forms | ForEach-Object { , [W]::Of($_.Id, $null) } | Where-Object { [Math]::Abs(($_[3] - $_[1]) - $area.Height) -le 2 -and [Math]::Abs(($_[2] - $_[0]) - $area.Width / 2) -le 2 })
Check 'two windows fill the halves' ($placed.Count -eq 2) (($forms | ForEach-Object { [W]::Of($_.Id, $null) -join ',' }) -join ' | ')
Start-Sleep -Seconds 3
Down $win; Tap $tab; Start-Sleep -Milliseconds 900; Shot '09-as-a-group'
Tap $esc; Up $win; Start-Sleep -Milliseconds 500

# the Group button itself, by mouse; the pointer first leaves the tiles
Down $win; Tap $tab; Start-Sleep -Milliseconds 500
$p = [W]::Of($app.Id, 'AmysTab')
$middle = ($p[0] + $p[2]) / 2
Click ([int]($middle + [Math]::Min(250, ($p[2] - $p[0]) / 2 - 22) - 40)) ($p[1] + 45)
Up $win; Start-Sleep -Milliseconds 500; Shot '10-button'
Check 'the Group button keeps the switcher open' ([W]::Of($app.Id, 'AmysTab') -ne $null) ''
Tap $esc; Start-Sleep -Milliseconds 300; Shot '11-back'
Tap $esc; Start-Sleep -Milliseconds 400
Check 'Esc twice closes it' ([W]::Of($app.Id, 'AmysTab') -eq $null) ''

# searching the computer: by name, then by the text inside
$docs = [Environment]::GetFolderPath('MyDocuments'); $school = Join-Path $docs 'School'; New-Item -ItemType Directory -Force $school | Out-Null
Set-Content (Join-Path $school 'zebra report.txt') "nothing special`nline two`n`tindented"; Set-Content (Join-Path $school 'zebra old.txt') 'old'
Set-Content (Join-Path $school 'plain.txt') 'the violet umbrella is here'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::Open((Join-Path $school 'letter.docx'), 'Create'); $w = New-Object IO.StreamWriter $zip.CreateEntry('word/document.xml').Open()
$w.Write('<w:document><w:p><w:r><w:t>My viol</w:t></w:r><w:r><w:t>et umbrella &amp; me</w:t></w:r></w:p></w:document>'); $w.Dispose(); $zip.Dispose()
[IO.File]::WriteAllBytes((Join-Path $school 'paper.pdf'), [Convert]::FromBase64String('JVBERi0xLjQKMSAwIG9iajw8L1R5cGUvQ2F0YWxvZy9QYWdlcyAyIDAgUj4+ZW5kb2JqCjIgMCBvYmo8PC9UeXBlL1BhZ2VzL0tpZHNbMyAwIFJdL0NvdW50IDE+PmVuZG9iagozIDAgb2JqPDwvVHlwZS9QYWdlL1BhcmVudCAyIDAgUi9NZWRpYUJveFswIDAgNjEyIDc5Ml0vQ29udGVudHMgNCAwIFIvUmVzb3VyY2VzPDwvRm9udDw8L0YxIDUgMCBSPj4+Pj4+ZW5kb2JqCjQgMCBvYmo8PC9MZW5ndGggNzY+PnN0cmVhbQpCVCAvRjEgMjQgVGYgNzIgNzAwIFRkIChSZW50YWwgY29udHJhY3Qgc2lnbmVkIGJ5IEFteXMgUHVwcHkgaW4gSGFub2kpIFRqIEVUCmVuZHN0cmVhbWVuZG9iago1IDAgb2JqPDwvVHlwZS9Gb250L1N1YnR5cGUvVHlwZTEvQmFzZUZvbnQvSGVsdmV0aWNhPj5lbmRvYmoKeHJlZgowIDYKMDAwMDAwMDAwMCA2NTUzNSBmIAowMDAwMDAwMDA5IDAwMDAwIG4gCjAwMDAwMDAwNTIgMDAwMDAgbiAKMDAwMDAwMDEwMSAwMDAwMCBuIAowMDAwMDAwMjExIDAwMDAwIG4gCjAwMDAwMDAzMzIgMDAwMDAgbiAKdHJhaWxlcjw8L1NpemUgNi9Sb290IDEgMCBSPj4Kc3RhcnR4cmVmCjM5MwolJUVPRgo='))
$i = New-Object Drawing.Bitmap 1200, 500; $g = [Drawing.Graphics]::FromImage($i); $g.Clear('White'); $g.DrawString("COFFEE RECEIPT`nviolet umbrella", (New-Object Drawing.Font 'Arial', 60), [Drawing.Brushes]::Black, 40, 80); $i.Save((Join-Path $school 'IMG_1.png')); $g.Dispose(); $i.Dispose()
$clock.Restart(); Down $win; Tap $tab; while (-not [W]::Of($app.Id, 'AmysTab') -and $clock.ElapsedMilliseconds -lt 4000) { Start-Sleep -Milliseconds 5 }; "      a later opening took $($clock.ElapsedMilliseconds) ms"; Tap $esc; Up $win; Start-Sleep -Milliseconds 300
OpenSearch 'zebra'; Start-Sleep -Seconds 6; Shot '20-files'
Tap $enter; Start-Sleep -Seconds 3; Shot '21-opened'
Check 'Enter opens the file that was found' ([W]::Front() -like 'zebra*') ([W]::Front())
OpenSearch 'bra'; Start-Sleep -Milliseconds 1200; Shot '20b-middle-of-a-word'; Tap $esc; Start-Sleep -Milliseconds 400
# answers on the spot
OpenSearch '25*4+10'; Start-Sleep -Milliseconds 900; Shot '21a-sum'; Tap $enter; Start-Sleep -Milliseconds 700
Check 'Enter copies the answer of a sum' ((Get-Clipboard) -eq '110') (Get-Clipboard)
OpenSearch '100 usd'; Start-Sleep -Milliseconds 5000; Shot '21b-money'; Tap $enter; Start-Sleep -Milliseconds 700
Check 'and of money' ([double](Get-Clipboard) -gt 1000000) (Get-Clipboard)
$look = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
OpenSearch 'dark mode'; Start-Sleep -Milliseconds 900; Shot '21c-command'; Tap $enter; Start-Sleep -Milliseconds 1500
Check 'a command runs' ((Get-ItemProperty $look).AppsUseLightTheme -eq 0) ''
OpenSearch 'light mode'; Start-Sleep -Milliseconds 900; Tap $enter; Start-Sleep -Milliseconds 1500
Check 'and the other way' ((Get-ItemProperty $look).AppsUseLightTheme -eq 1) ''
# whole sentences
OpenSearch 'mo notepad giup t di'; Start-Sleep -Milliseconds 1200; Shot '21d-open-app'; Tap $enter; Start-Sleep -Seconds 4; Shot '21e-app-opened'
Check 'a sentence opens an app' ([W]::Front() -like '*Notepad*') ([W]::Front())
OpenSearch 'tat notepad'; Start-Sleep -Milliseconds 1200; Tap $enter; Start-Sleep -Seconds 2
Check 'and closes it' (@(Get-Process notepad -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 }).Count -eq 0) ''
OpenSearch 'tat may'; Start-Sleep -Milliseconds 1200; Shot '21f-shutdown'; Tap $enter; Start-Sleep -Milliseconds 700; Shot '21g-asks-again'
Check 'shutting down asks first' ([W]::Of($app.Id, 'AmysTab') -ne $null) ''
Tap $esc; Start-Sleep -Milliseconds 400
Check 'and Esc leaves it' ([W]::Of($app.Id, 'AmysTab') -eq $null) ''
$list = "$env:APPDATA\AmysTab\reminders.txt"
OpenSearch 'nhac t uong nuoc sau 6 giay'; Start-Sleep -Milliseconds 1200; Shot '21h-remind'; Tap $enter; Start-Sleep -Milliseconds 900; Shot '21i-noted'
Check 'a reminder is kept' ((Test-Path $list) -and (Get-Content $list -Raw) -like '*uong nuoc*') ''
Start-Sleep -Milliseconds 5600; Shot '21j-reminded'
Check 'and told in time' ([W]::Of($app.Id, 'AmysTab') -ne $null -and -not (Get-Content $list -Raw)) ''
$p = [W]::Of($app.Id, 'AmysTab'); if ($p) { Click ($p[0] + 14 + 14 + 76 + 14 + 16) ($p[3] - 14 - 12 - 14) }
Check 'a click sends the note away' ([W]::Of($app.Id, 'AmysTab') -eq $null) ''
OpenSearch '5 km sang mile'; Start-Sleep -Milliseconds 900; Shot '21k-units'; Tap $enter; Start-Sleep -Milliseconds 600
Check 'units are changed' ((Get-Clipboard) -like '3?1069') (Get-Clipboard)
OpenSearch 'qwxz abc'; Start-Sleep -Milliseconds 1500; Shot '21l-web'; Tap $esc; Start-Sleep -Milliseconds 300
OpenSearch 'cai dat am thanh'; Start-Sleep -Milliseconds 900; Shot '21m-settings'; Tap $esc; Start-Sleep -Milliseconds 300
OpenSearch 'an het cua so'; Start-Sleep -Milliseconds 900; Tap $enter; Start-Sleep -Seconds 2
Check 'the desktop shows' (@($forms | Where-Object { $_.Refresh(); [W]::IsIconic($_.MainWindowHandle) }).Count -gt 0 -or [W]::Front() -notin 'Mot', 'Hai', 'Ba') ([W]::Front()); Shot '21n-desktop'
OpenSearch 'an het cua so'; Start-Sleep -Milliseconds 900; Tap $enter; Start-Sleep -Seconds 2
OpenSearch 'letter'; Start-Sleep -Milliseconds 1500; Down 0xA2; Tap $enter; Up 0xA2; Start-Sleep -Seconds 4; Shot '22-in-folder'
Check 'Ctrl+Enter shows it in its folder' ([W]::Front() -like '*School*') ([W]::Front())
OpenSearch 'ba'; Start-Sleep -Milliseconds 1200; Shot '23-both'
Tap 0x28; Start-Sleep -Milliseconds 500; Shot '24-down'; Tap $esc; Start-Sleep -Milliseconds 400
OpenSearch 'violet umbrella'; Start-Sleep -Milliseconds 900; Shot '25-names-only'
Down 0xA2; Tap 0x44; Up 0xA2; Start-Sleep -Seconds 2; Shot '26-deep'
Check 'the deep search is remembered' (@(Get-Content $file) -contains 'searchDeep=1') ''
$texts = "$env:LOCALAPPDATA\AmysTab\search\texts"
function Texts { if (-not (Test-Path $texts)) { return '' }; $f = [IO.File]::Open($texts, 'Open', 'Read', 'ReadWrite'); $r = New-Object IO.StreamReader $f; $r.ReadToEnd(); $r.Dispose() }
# reading pictures takes as long as the machine needs
$clock = [Diagnostics.Stopwatch]::StartNew(); while ((Texts) -notlike '*coffee receipt*' -and $clock.ElapsedMilliseconds -lt 45000) { Start-Sleep -Seconds 1 }
"      the pictures were read after $($clock.Elapsed.TotalSeconds) s"
Start-Sleep -Seconds 1; Shot '27-deep-read'
$p = [W]::Of($app.Id, 'AmysTab'); Click ($p[0] + 160) ($p[1] + 22 + 46 + 14 + 34 + 12 + 44 + 46 + 21); Start-Sleep -Seconds 3; Shot '28-clicked'
Check 'a click opens a result' ([W]::Of($app.Id, 'AmysTab') -eq $null) ''
$read = Texts
Check 'it reads text files and Word' (([regex]::Matches($read, 'My violet umbrella & me')).Count -eq 1 -and $read -like '*the violet umbrella is here*') ''
Check 'it reads PDF' ($read -like '*Rental contract*') ''
Check 'it reads pictures' ($read -like '*coffee receipt*') ''
OpenSearch 'ba'; Start-Sleep -Milliseconds 1200
$p = [W]::Of($app.Id, 'AmysTab'); $starY = $p[3] - 22 - 40 - (44 + 46 + 42 * 5 + 12) + 22; Click ($p[2] - 22 - 12 - 35) $starY; Start-Sleep -Milliseconds 700; Shot '29-files-first'
Check 'the star puts the files first' (@(Get-Content $file) -contains 'searchFilesFirst=1') ''
Tap $esc; Start-Sleep -Milliseconds 300
Get-Process notepad, msedge, wordpad, mspaint, Photos -ErrorAction SilentlyContinue | Stop-Process -Force
(New-Object -ComObject Shell.Application).Windows() | ForEach-Object { $_.Quit() }
Start-Sleep -Seconds 1

$app.Refresh()
Check 'the app is still running after all that' (-not $app.HasExited) ''
Check 'and logged nothing' (-not (Test-Path $log)) $(if (Test-Path $log) { Get-Content $log -Raw })
$forms + $app | Stop-Process -Force -ErrorAction SilentlyContinue
exit $failed
}

# other looks and other keys, set the way the settings window saves them
New-Item -ItemType Directory -Force (Split-Path $file) | Out-Null
$looks = @(
  @('12-icons', @('style=Icons', 'colors=Midnight')),
  @('13-titles', @('style=Titles', 'colors=Pastel')),
  @('14a-flowing-dark-small', @('colors=Flowing', 'appearance=Dark', 'size=Small')),
  @('14b-midnight-light-large', @('colors=Midnight', 'appearance=Light', 'size=Large')),
  @('14-dark', @('style=Thumbnails', 'colors=Puppy', 'appearance=Dark', 'puppies=0')))
foreach ($look in $looks) {
  Check "still running before $($look[0])" (-not $app.HasExited) ''
  Stop-Process $app -Force; Start-Sleep -Milliseconds 500
  Set-Content $file ($look[1] + 'key.Open=2:32')
  $app = Start-Process $installed -PassThru -ArgumentList '--hidden'; Start-Sleep -Seconds 3
  Down 0xA2; Tap 0x20; Start-Sleep -Milliseconds 600
  Tap 0x47; Tap $enter; Up 0xA2; Start-Sleep -Milliseconds 400; Shot $look[0]
  Check "$($look[0]) opens with Ctrl+Space" ([W]::Of($app.Id, 'AmysTab') -ne $null) ''
  Tap $esc; Tap $esc; Start-Sleep -Milliseconds 300
}

# a new day opens an item: the puppy says so, and one click puts it on
Stop-Process $app -Force; Start-Sleep -Milliseconds 500
Set-Content $file @('style=Titles', 'key.Open=2:32', 'days=1', 'lastDay=2020-01-01', 'holidays=0', 'nights=0', 'outfit0=pearls')
$app = Start-Process $installed -PassThru -ArgumentList '--hidden'; Start-Sleep -Seconds 3
Down 0xA2; Tap 0x20; Start-Sleep -Milliseconds 350; Shot '14c-before-news'; Start-Sleep -Milliseconds 1100; Shot '14d-news'
$p = [W]::Of($app.Id, 'AmysTab'); $image = [System.Drawing.Bitmap]::FromFile((Resolve-Path "$Out/14d-news.png")); $at = $null
for ($y = [Math]::Max(0, $p[1] - 200); $y -lt $p[1] -and -not $at; $y += 3) { for ($x = $p[0]; $x -lt $p[2]; $x += 3) { $c = $image.GetPixel($x, $y); if ($c.R -eq 0x8B -and $c.G -eq 0x7C -and $c.B -eq 0xF8) { $at = @($x, $y); break } } }
$image.Dispose()
Check 'the puppy tells about the new item' ($at -ne $null) ''
if ($at) { Click ($at[0] + 12) ($at[1] + 10) }
Shot '14e-worn'
Check 'one click puts it on' (@(Get-Content $file) -contains 'outfit0=pearls,star') ((Get-Content $file) -join ' ')
Check 'and leaves the switcher open' ([W]::Of($app.Id, 'AmysTab') -ne $null) ''
Up 0xA2; Tap $esc; Start-Sleep -Milliseconds 300
$away = { @($forms | Where-Object { $_.Refresh(); $_.MainWindowHandle -ne 0 -and [W]::IsIconic($_.MainWindowHandle) }).Count }
Down 0xA2; Tap 0x20; Start-Sleep -Milliseconds 500; Tap 0x4D; Start-Sleep -Milliseconds 500; Up 0xA2; Start-Sleep -Milliseconds 900
Check 'M minimizes, and letting go leaves it minimized' ((& $away) -eq 1) (& $away)

$icons = powershell -NoProfile -STA -ExecutionPolicy Bypass -File "$PSScriptRoot/icons.ps1" -Exe $Exe -Out $Out 2>&1 | Out-String
Check 'the icon by the clock wears every outfit' ($LASTEXITCODE -eq 0) $icons

# on a wide screen, a tall switcher sends the puppies to its sides, with their names and what they say
if (Get-Command Set-DisplayResolution -ErrorAction SilentlyContinue) {
  Stop-Process $app -Force; Start-Sleep -Milliseconds 500
  Set-DisplayResolution -Width 1600 -Height 900 -Force; Start-Sleep -Seconds 2
  Set-Content $file @('key.Open=2:32', 'days=2', 'lastDay=2020-01-01', 'holidays=0', 'outfit0=wizard,cape,wand', 'outfit1=strawberry,strawberrysuit,balloons', 'name0=Bong', 'name1=Mochi', 'searchFilesFirst=1')
  $app = Start-Process $installed -PassThru -ArgumentList '--hidden'; Start-Sleep -Seconds 3
  Down 0xA2; Tap 0x20; Start-Sleep -Milliseconds 300; Tap 0x46; Start-Sleep -Milliseconds 200; Up 0xA2; Start-Sleep -Milliseconds 1000; Shot '30a-wide'
  Letters 'zebra'; Start-Sleep -Milliseconds 1500; Shot '30b-beside'; Tap $esc; Tap $esc; Start-Sleep -Milliseconds 300
}

$app.Refresh()
Check 'the app is still running' (-not $app.HasExited) ''
$first = $app.Id
Start-Process $Exe; Start-Sleep -Seconds 5
$app = @(Get-Process AmysTab)
Check 'opening a download again replaces the running app' ($app.Count -eq 1 -and $app[0].Id -ne $first -and $app[0].Path -eq $installed) "$($app.Id)"
Check 'and keeps the settings' ((Get-Content $file -Raw) -like '*key.Open=2:32*') ''
$log = "$env:LOCALAPPDATA\AmysTab\log.txt"
Check 'nothing was logged' (-not (Test-Path $log)) $(if (Test-Path $log) { Get-Content $log -Raw })
$defender = "$env:ProgramFiles\Windows Defender\MpCmdRun.exe"
if (Test-Path $defender) { & $defender -Scan -ScanType 3 -File $installed -DisableRemediation | Select-Object -Last 3 }
Stop-Process -Id $app[0].Id -Force; Start-Sleep -Milliseconds 500
Set-Content $file @('style=Titles', 'key.Open=4:9')
$app = @(Start-Process $installed -PassThru -ArgumentList '--hidden'); Start-Sleep -Seconds 3
Down $win; Tap $tab; Start-Sleep -Milliseconds 700
Check 'the old default key becomes Win+Tab' ([W]::Of($app[0].Id, 'AmysTab') -ne $null) ''
Tap $esc; Up $win
Start-Process $installed -ArgumentList '--uninstall', '--quiet'; Start-Sleep -Seconds 6
Check 'uninstalling leaves nothing' (-not (Get-Process AmysTab -ErrorAction SilentlyContinue) -and -not (Test-Path (Split-Path $installed)) -and -not (Test-Path $link) -and -not (Test-Path $listed) -and -not (Test-Path $file) -and -not (Get-ItemProperty $run).AmysTab) ''
Down $win; Tap $tab; Start-Sleep -Milliseconds 900; Shot '15-windows-own'; Tap $esc; Up $win
$forms | Stop-Process -Force -ErrorAction SilentlyContinue
exit $failed
