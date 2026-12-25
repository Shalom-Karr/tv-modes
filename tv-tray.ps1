# Taskbar icon with a menu for the TV modes.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type 'using System; using System.Runtime.InteropServices; public class TrayWin { [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t); [DllImport("user32.dll")] public static extern bool SetWindowDisplayAffinity(IntPtr h, uint a); }'
$single = [Threading.Mutex]::new($false, 'tv-modes-tray')
try { if (-not $single.WaitOne(0)) { exit 0 } } catch [Threading.AbandonedMutexException] {}
[void][Windows.Forms.Application]::SetHighDpiMode('PerMonitorV2')
[Windows.Forms.Application]::EnableVisualStyles()
# An error in any menu or timer goes to a log, never into a box on the screen
[Windows.Forms.Application]::SetUnhandledExceptionMode('CatchException')
function Write-TrayError($e) { try { [IO.File]::AppendAllText("$data\tray.log", "$(Get-Date -Format s) $("$e" -replace '\s+', ' ')`n") } catch {} }
[Windows.Forms.Application]::add_ThreadException({ Write-TrayError $_.Exception })

# Settings from config.json, or from the example until setup.ps1 made one
$config = Get-Content (@("$PSScriptRoot\config.json", "$PSScriptRoot\config.example.json") | Where-Object { Test-Path $_ } | Select-Object -First 1) -Raw | ConvertFrom-Json
$data = if ($env:TV_DATA) { $env:TV_DATA } else { "$env:LOCALAPPDATA\tv-modes" }
$applied = "$env:LOCALAPPDATA\Microsoft\PowerToys\FancyZones\applied-layouts.json"
$startLink = Join-Path ([Environment]::GetFolderPath('Startup')) 'TV modes.lnk'
$parkedLink = "$data\TV modes.lnk"

function Switch-Mode([string]$arguments) {
    Start-Process conhost.exe -ArgumentList "--headless pwsh.exe -NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\tv-mode.ps1`" $arguments"
}
function Add-Item($items, [string]$text, [scriptblock]$click, $tag) {
    $i = [Windows.Forms.ToolStripMenuItem]::new($text)
    $i.Tag = $tag
    if ($click) { $i.add_Click($click) }
    [void]$items.Add($i)
    $i
}
function Get-Layout {
    try {
        $tv = (Get-Content $applied -Raw | ConvertFrom-Json).'applied-layouts' | Where-Object { $_.device.monitor -eq $config.tvId } | Select-Object -First 1
        if ($tv.'applied-layout'.uuid -match '5F0E65C4A9(\d\d)') { return [int]$matches[1] }
    } catch {}
    0
}

$menu = [Windows.Forms.ContextMenuStrip]::new()
$menu.Font = [Drawing.Font]::new('Segoe UI', 10)
$showItem = Add-Item $menu.Items 'Show dashboard' { Switch-Mode 'show' }
$showItem.Font = [Drawing.Font]::new($menu.Font, 'Bold')
[void]$menu.Items.Add([Windows.Forms.ToolStripSeparator]::new())
$zones = Add-Item $menu.Items 'TV zones' { Switch-Mode 'zones' }
$widths = '1/3', '2/5', '1/2', '3/5', '2/3'
$layoutItems = foreach ($group in @{ Text = 'Right column, left side in one piece'; Ids = 2, 7, 1, 8, 3 }, @{ Text = 'Right column, left side split in two'; Ids = 5, 9, 4, 10, 6 }) {
    $parent = Add-Item $menu.Items $group.Text
    for ($n = 0; $n -lt 5; $n++) { Add-Item $parent.DropDownItems $widths[$n] { Switch-Mode "layout -Layout $($this.Tag)" } $group.Ids[$n] }
}
[void]$menu.Items.Add([Windows.Forms.ToolStripSeparator]::new())
$dashboard = Add-Item $menu.Items 'Side screen: dashboard' { if (-not $this.Checked) { Switch-Mode 'dashboard' } }
$meeting = Add-Item $menu.Items 'Side screen: meeting' { if (-not $this.Checked) { Switch-Mode 'meeting' } }
[void](Add-Item $menu.Items 'Regular screens (turn everything off)' { Switch-Mode 'regular' })
[void]$menu.Items.Add([Windows.Forms.ToolStripSeparator]::new())
$settings = Add-Item $menu.Items 'Settings'
[void](Add-Item $settings.DropDownItems 'Edit TV layouts' { Switch-Mode 'edit' })
[void](Add-Item $settings.DropDownItems 'Choose meeting background' {
    $d = [Windows.Forms.OpenFileDialog]::new()
    $d.Filter = 'Pictures|*.png;*.jpg;*.jpeg;*.bmp'
    if ($d.ShowDialog() -ne 'OK') { return }
    try {
        $img = [Drawing.Image]::FromFile($d.FileName)
        try { $img.Save("$data\meeting.png", [Drawing.Imaging.ImageFormat]::Png) } finally { $img.Dispose() }
        $icon.ShowBalloonTip(3000, 'TV modes', 'The next meeting will use this background.', 'Info')
    } catch { [void][Windows.Forms.MessageBox]::Show("That picture could not be used. $($_.Exception.Message)", 'TV modes') }
})
$autostart = Add-Item $settings.DropDownItems 'Turn on zones and dashboard at sign-in' {
    try {
        if (Test-Path $startLink) { Move-Item $startLink $parkedLink -Force } elseif (Test-Path $parkedLink) { Move-Item $parkedLink $startLink } else { throw 'Run setup.ps1 to create the startup entry again.' }
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, 'TV modes') }
}
[void](Add-Item $settings.DropDownItems 'Close this menu icon' { $icon.Visible = $false; [Windows.Forms.Application]::Exit() })

$menu.add_Opening({
    try {
        $zones.Checked = [bool](Get-Process PowerToys.FancyZones -ErrorAction SilentlyContinue)
        $current = if ($zones.Checked) { Get-Layout } else { 0 }
        foreach ($i in $layoutItems) { $i.Checked = $i.Tag -eq $current }
        $dashboard.Checked = [TrayWin]::FindWindow([NullString]::Value, 'TV Dashboard') -ne [IntPtr]::Zero
        $meeting.Checked = Test-Path "$data\background-before-meeting.txt"
        $autostart.Checked = Test-Path $startLink
    } catch { Write-TrayError $_ }
})

$bmp = [Drawing.Bitmap]::new(32, 32)
$g = [Drawing.Graphics]::FromImage($bmp)
$green = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(110, 231, 183))
$g.FillRectangle($green, 1, 4, 13, 12)
$g.FillRectangle($green, 1, 18, 13, 7)
$g.FillRectangle($green, 16, 4, 15, 21)
$g.FillRectangle($green, 9, 27, 14, 3)
$g.Dispose()
$icon = [Windows.Forms.NotifyIcon]::new()
$icon.Icon = [Drawing.Icon]::FromHandle($bmp.GetHicon())
$icon.Text = 'TV modes'
$icon.ContextMenuStrip = $menu
$show = $icon.GetType().GetMethod('ShowContextMenu', [Reflection.BindingFlags]'Instance,NonPublic')
# One click opens the menu, a double click the dashboard, so the menu waits until it is clear which one it is
$oneClick = [Windows.Forms.Timer]::new()
$oneClick.Interval = [Windows.Forms.SystemInformation]::DoubleClickTime
$oneClick.add_Tick({ $oneClick.Stop(); [void]$show.Invoke($icon, $null) })
$icon.add_MouseClick({ if ($_.Button -eq 'Left') { $oneClick.Start() } })
$icon.add_MouseDoubleClick({ if ($_.Button -eq 'Left') { $oneClick.Stop(); Switch-Mode 'show' } })
$icon.Visible = $true

# Small button on the meeting screen that goes back to the dashboard; hidden from screen sharing
$back = [Windows.Forms.Form]::new()
$back.FormBorderStyle = 'None'
$back.AutoScaleMode = 'None'
$back.StartPosition = 'Manual'
$back.Size = [Drawing.Size]::new(128, 36)
$back.ShowInTaskbar = $false
$back.TopMost = $true
$back.Opacity = 0.8
$back.BackColor = [Drawing.Color]::FromArgb(47, 138, 100)
$button = [Windows.Forms.Button]::new()
$button.Dock = 'Fill'
$button.FlatStyle = 'Flat'
$button.FlatAppearance.BorderSize = 0
$button.ForeColor = [Drawing.Color]::White
$button.Font = [Drawing.Font]::new('Segoe UI Semibold', 15, [Drawing.GraphicsUnit]::Pixel)
$button.Text = "$([char]0x2190) Dashboard"
$button.Cursor = 'Hand'
$button.AccessibleName = 'Back to dashboard'
$button.add_Click({ $script:quietUntil = (Get-Date).AddSeconds(15); $back.Hide(); Switch-Mode 'dashboard' })
$back.Controls.Add($button)
$script:quietUntil = Get-Date
$watch = [Windows.Forms.Timer]::new()
$watch.Interval = 700
$watch.add_Tick({
    try {
        $on = Test-Path "$data\meeting-area.txt"
        if ($on -and -not $back.Visible -and (Get-Date) -gt $script:quietUntil) {
            $x, $y, $w, $h = [int[]]([IO.File]::ReadAllText("$data\meeting-area.txt") -split ',')
            [void][TrayWin]::SetWindowDisplayAffinity($back.Handle, 0x11)
            $back.SetBounds($x + $w - 144, $y + $h - 52, 128, 36)
            $back.Show()
            # Moving to a screen with other scaling makes Windows resize the form, so set the size again
            $back.SetBounds($x + $w - 144, $y + $h - 52, 128, 36)
        } elseif (-not $on -and $back.Visible) { $back.Hide() }
    } catch {}
})
$watch.Start()

# Screens fix themselves: a few seconds after one is plugged in or out, put back what was on
function Get-Screens { $v = [Windows.Forms.SystemInformation]::VirtualScreen; "$([Windows.Forms.SystemInformation]::MonitorCount) $($v.X),$($v.Y) $($v.Width)x$($v.Height)" }
$script:screens = Get-Screens
$script:calm = 0
$repair = [Windows.Forms.Timer]::new()
$repair.Interval = 1500
$repair.add_Tick({
    $now = Get-Screens
    if ($now -ne $script:screens) { $script:screens = $now; $script:calm = 4 }
    elseif ($script:calm -gt 0 -and --$script:calm -eq 0) { Switch-Mode 'fix' }
})
$repair.Start()

# Meeting view by itself: the server says only whether a calendar meeting is on or starts within 2 minutes
$http = [Net.Http.HttpClient]::new()
$http.Timeout = [TimeSpan]::FromSeconds(20)
$script:asked = $null
$script:inMeeting = $false
$meetingCheck = [Windows.Forms.Timer]::new()
$meetingCheck.Interval = 10000
$meetingCheck.add_Tick({
    try {
        if ($script:asked -and -not $script:asked.IsCompleted) { return }
        $answer = if ($script:asked -and $script:asked.IsCompletedSuccessfully) { ($script:asked.Result | ConvertFrom-Json).now }
        $script:asked = $http.GetStringAsync("http://127.0.0.1:$(if ($config.port) { $config.port } else { 3050 })/api/meeting")
        if ($answer -eq $true -and -not $script:inMeeting) { $script:inMeeting = $true; Switch-Mode 'meeting-start' }
        elseif ($answer -eq $false -and ($script:inMeeting -or (Test-Path "$data\auto-meeting.txt"))) { $script:inMeeting = $false; Switch-Mode 'meeting-end' }
    } catch {}
})
$meetingCheck.Start()
# Windows 11 hides new icons behind the arrow; pin this one unless the user has already chosen
$pin = [Windows.Forms.Timer]::new()
$pin.Interval = 3000
$pin.add_Tick({
    $pin.Stop()
    try {
        Get-ChildItem 'HKCU:\Control Panel\NotifyIconSettings' | Where-Object { $_.GetValue('InitialTooltip') -eq 'TV modes' -and $null -eq $_.GetValue('IsPromoted') } |
            ForEach-Object { New-ItemProperty -LiteralPath $_.PSPath -Name IsPromoted -Value 1 -PropertyType DWord | Out-Null }
    } catch {}
})
$pin.Start()
[Windows.Forms.Application]::Run()
$icon.Dispose()
