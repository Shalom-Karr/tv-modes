param([Parameter(Mandatory)][ValidateSet('zones','dashboard','meeting','regular','layout','edit','start','fix','meeting-start','meeting-end','show','screens')][string]$Mode, [ValidateRange(1,10)][int]$Layout = 1)
$ErrorActionPreference = 'Stop'
# Settings from config.json, or from the example until setup.ps1 made one
$config = Get-Content (@("$PSScriptRoot\config.json", "$PSScriptRoot\config.example.json") | Where-Object { Test-Path $_ } | Select-Object -First 1) -Raw | ConvertFrom-Json
$data = if ($env:TV_DATA) { $env:TV_DATA } else { "$env:LOCALAPPDATA\tv-modes" }
$tvId = [string]$config.tvId
$dashboardId = [string]$config.sideId
$hz = if ($config.tvHz) { [int]$config.tvHz } else { 60 }
$layoutId = "{7B1D5C52-3A0E-4E63-9C41-5F0E65C4A9$('{0:D2}' -f $Layout)}"
$pt = "$env:LOCALAPPDATA\PowerToys"
$url = "http://127.0.0.1:$(if ($config.port) { $config.port } else { 3050 })/"
$log = "$data\switch.log"
$meetingBackground = "$data\meeting.png"
$savedBackground = "$data\background-before-meeting.txt"
$meetingArea = "$data\meeting-area.txt"
$autoMeeting = "$data\auto-meeting.txt"
$zonesBackground = "$data\zones.png"
$savedTvBackground = "$data\background-before-zones.txt"
$edgeProfile = "$data\edge"

Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
[ComImport, Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IDesktopWallpaper { void SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string m, [MarshalAs(UnmanagedType.LPWStr)] string w); [return: MarshalAs(UnmanagedType.LPWStr)] string GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string m); }
[ComImport, Guid("C2CF3110-460E-4FC1-B9D0-8A1C0C9CC4BD")] public class DesktopWallpaper {}
public class Tv {
 [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
 [DllImport("user32.dll")] static extern int SetWindowRgn(IntPtr h, IntPtr r, bool redraw);
 [DllImport("gdi32.dll")] static extern IntPtr CreateRectRgn(int l, int t, int r, int b);
 [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint p, ref RECT r, uint f);
 public static string Wallpaper(string id) { return ((IDesktopWallpaper)new DesktopWallpaper()).GetWallpaper(DevicePath(id)); }
 public static void SetWallpaper(string id, string file) { ((IDesktopWallpaper)new DesktopWallpaper()).SetWallpaper(DevicePath(id), file); }
 public static bool Taskbar(int[] a, bool show) { SetThreadDpiAwarenessContext((IntPtr)(-4)); bool found = false; int top = a[1]+a[3]; EnumWindows((h,l) => { var c = new StringBuilder(80); GetClassName(h,c,80); RECT r; if (c.ToString() == "Shell_SecondaryTrayWnd" && GetWindowRect(h,out r) && r.L >= a[0]-5 && r.L < a[0]+a[2]-5) { SetWindowRgn(h, show ? IntPtr.Zero : CreateRectRgn(0,0,0,0), true); ShowWindow(h, show ? 8 : 0); found = true; if (show) top = r.T; } return true; }, IntPtr.Zero); if (found) { var w = new RECT { L = a[0], T = a[1], R = a[0]+a[2], B = top }; SystemParametersInfo(0x2F, 0, ref w, 0); } return found; }
 public static string DevicePath(string id) { string r = null; if (string.IsNullOrEmpty(id)) return null; for (uint n = 0; r == null; n++) { var a = new DD(); a.cb = Marshal.SizeOf(a); if (!EnumDisplayDevices(null,n,ref a,0)) break; if ((a.Flags & 1) == 0) continue; var m = new DD(); m.cb = Marshal.SizeOf(m); if (EnumDisplayDevices(a.Name,0,ref m,1) && m.ID.Contains(id)) r = m.ID; } return r; }
 delegate bool CB(IntPtr h, IntPtr l);
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] struct DD { public int cb; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string Name; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=128)] public string Str; public int Flags; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=128)] public string ID; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=128)] public string Key; }
 [DllImport("user32.dll")] static extern bool EnumWindows(CB c, IntPtr l);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
 [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
 [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] struct DM { [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string dn; public short sv,dv,size,extra; public int fields,x,y,orient,fixedOut; public short color,duplex,yres,tt,collate; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string form; public short logpix; public int bpp,w,h,flags,freq,a,b,c,d,e,f,g,i; }
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool EnumDisplaySettings(string d, int n, ref DM m);
 [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
 [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int t, uint f);
 [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
 [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
 [DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr h, int c);
 [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int s);
 public static int Clear(int[] a) { SetThreadDpiAwarenessContext((IntPtr)(-4)); int n = 0; EnumWindows((h,l) => { var c = new StringBuilder(100); GetClassName(h,c,100); var k = c.ToString(); if (!IsWindowVisible(h) || IsIconic(h) || k == "Progman" || k == "WorkerW" || k.StartsWith("Shell_")) return true; var t = new StringBuilder(4); if (GetWindowText(h,t,4) == 0) return true; int cl; if (DwmGetWindowAttribute(h,14,out cl,4) == 0 && cl != 0) return true; RECT r; GetWindowRect(h,out r); bool hit = r.L < a[0]+a[2]-10 && r.R > a[0]+10 && r.T < a[1]+a[3]-10 && r.B > a[1]+10; if (hit) { ShowWindowAsync(h,7); n++; } return true; }, IntPtr.Zero); return n; }
 public static int[] Area(string id) { var n = Display(id); if (n == null) return null; var m = new DM(); m.size = (short)Marshal.SizeOf(m); return EnumDisplaySettings(n,-1,ref m) ? new[]{m.x,m.y,m.w,m.h} : null; }
 [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(long p, uint f);
 [DllImport("shcore.dll")] static extern int GetDpiForMonitor(IntPtr m, int t, out uint x, out uint y);
 // Chromium lays screens out side by side in scaled units, so a real x has to be converted
 public static string ScaledPoint(int[] a) { SetThreadDpiAwarenessContext((IntPtr)(-4)); double x = 0; for (uint n = 0;; n++) { var d = new DD(); d.cb = Marshal.SizeOf(d); if (!EnumDisplayDevices(null,n,ref d,0)) break; if ((d.Flags & 1) == 0) continue; var m = new DM(); m.size = (short)Marshal.SizeOf(m); if (!EnumDisplaySettings(d.Name,-1,ref m)) continue; uint dx = 96, dy; GetDpiForMonitor(MonitorFromPoint(((long)(m.y+5) << 32) | (uint)(m.x+5), 2), 0, out dx, out dy); double w = m.w * 96.0 / dx; if (a[0] > 0 && m.x >= 0 && m.x < a[0]) x += w; if (a[0] < 0 && m.x < 0 && m.x >= a[0]) x -= w; } return ((int)x + 100) + "," + (a[1] + 100); }
 public static int Hz(string id) { var n = Display(id); if (n == null) return 0; var m = new DM(); m.size = (short)Marshal.SizeOf(m); return EnumDisplaySettings(n,-1,ref m) ? m.freq : 0; }
 public static void Move(IntPtr h, int[] a) { SetThreadDpiAwarenessContext((IntPtr)(-4)); SetWindowPos(h, IntPtr.Zero, a[0], a[1], a[2], a[3], 0x14); }
 public static bool IsAt(IntPtr h, int[] a) { SetThreadDpiAwarenessContext((IntPtr)(-4)); RECT r; return GetWindowRect(h, out r) && r.L == a[0] && r.T == a[1] && r.R == a[0]+a[2] && r.B == a[1]+a[3]; }
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool EnumDisplayDevices(string d, uint n, ref DD x, uint f);
 public static IntPtr Dashboard() { return Titled("TV Dashboard"); }
 public static IntPtr Titled(string title) { IntPtr r = IntPtr.Zero; EnumWindows((h,l) => { var t = new StringBuilder(200); var c = new StringBuilder(100); GetWindowText(h,t,200); GetClassName(h,c,100); if (IsWindowVisible(h) && t.ToString() == title && c.ToString().StartsWith("Chrome_WidgetWin")) { r = h; return false; } return true; }, IntPtr.Zero); return r; }
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] struct MI { public int cb; public RECT m, w; public uint f; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string name; }
 [DllImport("user32.dll")] static extern bool GetCursorPos(out long p);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool GetMonitorInfo(IntPtr m, ref MI i);
 // The screen with the mouse, or the main screen when the mouse is on the screen named here
 public static int[] Here(string notOn) { SetThreadDpiAwarenessContext((IntPtr)(-4)); long p; GetCursorPos(out p); var i = new MI(); i.cb = Marshal.SizeOf(i); GetMonitorInfo(MonitorFromPoint(p,2), ref i); if (i.name == notOn) GetMonitorInfo(MonitorFromPoint(0,1), ref i); return new[]{i.m.L,i.m.T,i.m.R-i.m.L,i.m.B-i.m.T}; }
 public static bool IsOn(IntPtr h, int[] a) { SetThreadDpiAwarenessContext((IntPtr)(-4)); RECT r; if (!GetWindowRect(h, out r)) return false; int x = (r.L+r.R)/2, y = (r.T+r.B)/2; return x >= a[0] && x < a[0]+a[2] && y >= a[1] && y < a[1]+a[3]; }
 public static void Show(IntPtr h, int c) { ShowWindow(h, c); }
 // Every connected screen: hardware id, size, refresh rate, model
 public static string[] Screens() { var o = new System.Collections.Generic.List<string>(); for (uint n = 0;; n++) { var a = new DD(); a.cb = Marshal.SizeOf(a); if (!EnumDisplayDevices(null,n,ref a,0)) break; if ((a.Flags & 1) == 0) continue; var m = new DD(); m.cb = Marshal.SizeOf(m); if (!EnumDisplayDevices(a.Name,0,ref m,1)) continue; var d = new DM(); d.size = (short)Marshal.SizeOf(d); EnumDisplaySettings(a.Name,-1,ref d); var id = m.ID.Split('#'); o.Add((id.Length > 1 ? id[1] : m.ID) + "|" + d.w + "x" + d.h + "|" + d.freq + "|" + ((a.Flags & 4) != 0 ? "main" : "") + "|" + m.Str); } return o.ToArray(); }
 public static void Close(IntPtr h) { PostMessage(h, 0x10, IntPtr.Zero, IntPtr.Zero); }
 public static string Display(string id) { if (string.IsNullOrEmpty(id)) return null; for (uint n = 0;; n++) { var a = new DD(); a.cb = Marshal.SizeOf(a); if (!EnumDisplayDevices(null,n,ref a,0)) return null; if ((a.Flags & 1) == 0) continue; var m = new DD(); m.cb = Marshal.SizeOf(m); if (EnumDisplayDevices(a.Name,0,ref m,1) && m.ID.Contains(id)) return a.Name; } }
}
"@

function Stop-Zones {
    Stop-Process -Name PowerToys -Force -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 25 -and (Get-Process PowerToys.FancyZones -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 200 }
    Stop-Process -Name PowerToys.FancyZones -Force -ErrorAction SilentlyContinue
    if ((Test-Path $savedTvBackground) -and [Tv]::Area($tvId)) {
        [Tv]::SetWallpaper($tvId, [IO.File]::ReadAllText($savedTvBackground))
        [IO.File]::Delete($savedTvBackground)
    }
}
# The gaps between zones show the wallpaper, so a plain color turns them into clean divider lines
function Set-ZonesBackground {
    if (Test-Path $savedTvBackground) { return }
    if (-not (Test-Path $zonesBackground)) {
        Add-Type -AssemblyName System.Drawing
        $bmp = [Drawing.Bitmap]::new(1920, 1080)
        $g = [Drawing.Graphics]::FromImage($bmp)
        $g.Clear([Drawing.Color]::FromArgb(71, 85, 105))
        $bmp.Save($zonesBackground, [Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $bmp.Dispose()
    }
    [IO.File]::WriteAllText($savedTvBackground, [Tv]::Wallpaper($tvId))
    [Tv]::SetWallpaper($tvId, $zonesBackground)
}
function Close-Dashboard {
    $h = [Tv]::Dashboard()
    if ($h -eq [IntPtr]::Zero) { return }
    [Tv]::Close($h)
    for ($i = 0; $i -lt 25 -and [Tv]::Dashboard() -ne [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 200 }
    if ([Tv]::Dashboard() -ne [IntPtr]::Zero) { throw 'The dashboard window did not close.' }
}
function Enter-Meeting {
    $area = [Tv]::Area($dashboardId)
    if (-not $area) { return }
    [void][Tv]::Clear($area)
    if (-not (Test-Path $meetingBackground)) {
        Add-Type -AssemblyName System.Drawing
        $bmp = [Drawing.Bitmap]::new(1920, 1080)
        $g = [Drawing.Graphics]::FromImage($bmp)
        $g.Clear([Drawing.Color]::FromArgb(24, 29, 38))
        $glow = [Drawing.Drawing2D.GraphicsPath]::new()
        $glow.AddEllipse(-500, -700, 2920, 2000)
        $brush = [Drawing.Drawing2D.PathGradientBrush]::new($glow)
        $brush.CenterColor = [Drawing.Color]::FromArgb(58, 68, 84)
        $brush.SurroundColors = @([Drawing.Color]::FromArgb(24, 29, 38))
        $g.FillPath($brush, $glow)
        $bmp.Save($meetingBackground, [Drawing.Imaging.ImageFormat]::Png)
        $brush.Dispose(); $glow.Dispose(); $g.Dispose(); $bmp.Dispose()
    }
    if (-not (Test-Path $savedBackground)) { [IO.File]::WriteAllText($savedBackground, [Tv]::Wallpaper($dashboardId)) }
    [Tv]::SetWallpaper($dashboardId, $meetingBackground)
    # Explorer redraws the taskbar after a wallpaper change, so hide it again once that settles
    foreach ($wait in 0, 1000) { Start-Sleep -Milliseconds $wait; [void][Tv]::Taskbar($area, $false) }
    [IO.File]::WriteAllText($meetingArea, $area -join ',')
}
function Exit-Meeting {
    [IO.File]::Delete($meetingArea)
    $area = [Tv]::Area($dashboardId)
    if (-not $area -or -not (Test-Path $savedBackground)) { return }
    [void][Tv]::Taskbar($area, $true)
    [Tv]::SetWallpaper($dashboardId, [IO.File]::ReadAllText($savedBackground))
    [IO.File]::Delete($savedBackground)
}
# What should be on: the last switch since the computer started. A start without the TV still wants both.
function Get-Wanted([string[]]$lines, [datetime]$boot) {
    $last = $lines | Where-Object { $_ -match '^(\S+) (\w+).* ok zones=(\w+) dashboard=(\w+)' -and $Matches[2] -notin 'fix', 'show' -and [datetime]$Matches[1] -ge $boot } | Select-Object -Last 1
    if (-not $last -or $last -notmatch '^(\S+) (\w+).* ok zones=(\w+) dashboard=(\w+)') { return @{ Zones = $false; Dashboard = $false } }
    @{ Zones = $Matches[3] -eq 'True' -or $Matches[2] -eq 'start'; Dashboard = $Matches[4] -eq 'True' -or $Matches[2] -eq 'start' }
}
# After a screen was plugged in or out: put back what was on, never turn on what was off
function Repair-Screens {
    $boot = (Get-Date).AddMilliseconds(-[Environment]::TickCount64)
    $want = Get-Wanted @(if (Test-Path $log) { [IO.File]::ReadAllLines($log) }) $boot
    if ([Tv]::Area($tvId)) {
        if ([Tv]::Hz($tvId) -lt $hz - 1) { & "$PSScriptRoot\tv-hz.ps1" -Id $tvId -Hz $hz -Save | Out-Null }
        if ($want.Zones -and -not $zonesOn) { Start-Zones }
        elseif ($zonesOn -and (Test-Path $savedTvBackground)) { [Tv]::SetWallpaper($tvId, $zonesBackground) }
    }
    $area = [Tv]::Area($dashboardId)
    if (-not $area) { return }
    if (Test-Path $meetingArea) { [Tv]::SetWallpaper($dashboardId, $meetingBackground); [void][Tv]::Taskbar($area, $false); [IO.File]::WriteAllText($meetingArea, $area -join ','); return }
    $h = [Tv]::Dashboard()
    if ($h -eq [IntPtr]::Zero) { if ($want.Dashboard) { Start-Dashboard }; return }
    for ($i = 0; $i -lt 15 -and -not [Tv]::IsAt($h, $area); $i++) { [Tv]::Move($h, $area); Start-Sleep -Milliseconds 300 }
}
function Test-Server { try { (Invoke-WebRequest $url -TimeoutSec 2 -NoProxy).Content -match 'TV Dashboard' } catch { $false } }

function Start-Zones([switch]$ForceLayout) {
    if (-not [Tv]::Area($tvId)) { throw 'The TV is not connected, or its id is not in config.json. Run: tv-mode.ps1 screens' }
    if (-not (Get-Process PowerToys -ErrorAction SilentlyContinue)) { Start-Process "$pt\PowerToys.exe" }
    $cli = "$pt\FancyZonesCLI.exe"
    for ($i = 0; $i -lt 50 -and -not (Get-Process PowerToys.FancyZones -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 200 }
    $found = @()
    for ($i = 0; $i -lt 10 -and $found.Count -eq 0; $i++) {
        Start-Sleep -Milliseconds 700
        $found = @([regex]::Matches((& $cli get-monitors | Out-String), '(?ms)^Monitor (\d+):\s*?\n\s*Monitor: (\S+).*?Active Layout: (\S+)'))
    }
    if ($found.Count -eq 0) { throw 'FancyZones did not report any screens.' }
    foreach ($m in $found) {
        $isTv = $m.Groups[2].Value -eq $tvId
        if ($m.Groups[3].Value -ne 'priority-grid' -and -not ($isTv -and $ForceLayout)) { continue }
        $name = if ($isTv) { $layoutId } else { 'blank' }
        $out = & $cli set-layout $name --monitor $m.Groups[1].Value 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { throw "FancyZones refused the layout: $out" }
    }
    Set-ZonesBackground
}
function Start-Server {
    if (Test-Server) { return }
    Start-Process node.exe -ArgumentList "`"$PSScriptRoot\server.js`"" -WindowStyle Hidden
    for ($i = 0; $i -lt 25 -and -not (Test-Server); $i++) { Start-Sleep -Milliseconds 200 }
    if (-not (Test-Server)) { throw 'The dashboard server did not start.' }
}
# Your own dashboard window, on the screen with the mouse, never on the TV. The side screen stays as it is
$ownTitle = 'My Dashboard'
function Show-Own {
    $here = [Tv]::Here([Tv]::Display($tvId))
    $side = [Tv]::Dashboard()
    if ($side -ne [IntPtr]::Zero -and [Tv]::IsOn($side, $here)) { & "$PSScriptRoot\front.ps1" $side; return }
    Start-Server
    $h = [Tv]::Titled($ownTitle)
    if ($h -eq [IntPtr]::Zero) {
        Start-Process msedge.exe -ArgumentList "--app=$url`?own", "--user-data-dir=`"$edgeProfile`"", '--no-first-run', '--no-default-browser-check', "--window-position=$([Tv]::ScaledPoint($here))", '--window-size=1200,700'
        for ($i = 0; $i -lt 75 -and ($h = [Tv]::Titled($ownTitle)) -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 200 }
        if ($h -eq [IntPtr]::Zero) { throw 'The dashboard window did not open.' }
    }
    [Tv]::Show($h, 9)
    if (-not [Tv]::IsOn($h, $here)) { [Tv]::Move($h, @(($here[0] + 60), ($here[1] + 60), 1200, 700)); Start-Sleep -Milliseconds 200 }
    [Tv]::Show($h, 3)
    & "$PSScriptRoot\front.ps1" $h
}
# A meeting may share the screen, so the own window goes out of sight as well
function Hide-Own { $h = [Tv]::Titled($ownTitle); if ($h -ne [IntPtr]::Zero) { [Tv]::Show($h, 6) } }
function Start-Dashboard {
    Start-Server
    $area = [Tv]::Area($dashboardId)
    if (-not $area) { throw "The dashboard screen ($dashboardId) is not connected." }
    Start-Process msedge.exe -ArgumentList "--app=$url", "--user-data-dir=`"$edgeProfile`"", '--no-first-run', '--no-default-browser-check', "--window-position=$([Tv]::ScaledPoint($area))", '--window-size=1200,700', '--start-fullscreen'
    for ($i = 0; $i -lt 75 -and [Tv]::Dashboard() -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 200 }
    $h = [Tv]::Dashboard()
    if ($h -eq [IntPtr]::Zero) { throw 'The dashboard window did not open.' }
    for ($i = 0; $i -lt 15; $i++) {
        if ([Tv]::IsAt($h, $area)) { return }
        Start-Sleep -Milliseconds 300
        if (-not [Tv]::IsAt($h, $area)) { [Tv]::Move($h, $area) }
    }
    throw 'The dashboard opened but could not be moved to its screen.'
}

if ($Mode -eq 'screens') { [Tv]::Screens() | ForEach-Object { $p = $_ -split '\|'; [pscustomobject]@{ Id = $p[0]; Size = $p[1]; Hz = $p[2]; Main = $p[3]; Model = $p[4] } }; return }
[void][IO.Directory]::CreateDirectory((Split-Path $log))
$lock = [Threading.Mutex]::new($false, 'tv-modes-switch')
try { $free = $lock.WaitOne($(if ($Mode -in 'zones', 'dashboard') { 0 } else { 20000 })) } catch [Threading.AbandonedMutexException] { $free = $true }
if (-not $free) { exit 0 }
try {
    $zonesOn = [bool](Get-Process PowerToys.FancyZones -ErrorAction SilentlyContinue)
    $dashboardOn = [Tv]::Dashboard() -ne [IntPtr]::Zero
    if ($Mode -in 'dashboard', 'meeting', 'regular', 'start') { [IO.File]::Delete($autoMeeting) }
    switch ($Mode) {
        'zones' { if ($zonesOn) { Stop-Zones } else { Start-Zones } }
        'dashboard' { if (-not $dashboardId) { Show-Own } elseif ($dashboardOn) { Hide-Own; Close-Dashboard; Enter-Meeting } else { Exit-Meeting; Start-Dashboard } }
        'show' { Show-Own }
        'meeting' { Hide-Own; Close-Dashboard; Enter-Meeting }
        'regular' { Close-Dashboard; Exit-Meeting; Stop-Zones }
        'layout' { Start-Zones -ForceLayout }
        'edit' { if (-not $zonesOn) { Start-Zones }; & "$pt\FancyZonesCLI.exe" open-editor | Out-Null }
        'fix' { Repair-Screens }
        'meeting-start' { Hide-Own; if ($dashboardOn) { Close-Dashboard; Enter-Meeting; [IO.File]::WriteAllText($autoMeeting, '') } }
        'meeting-end' {
            # Only undo our own switch, and only if the meeting view is still up
            $undo = (Test-Path $autoMeeting) -and (Test-Path $meetingArea)
            [IO.File]::Delete($autoMeeting)
            if ($undo) { Exit-Meeting; Start-Dashboard }
        }
        'start' {
            for ($i = 0; $i -lt 60 -and -not ((-not $tvId -or [Tv]::Area($tvId)) -and (-not $dashboardId -or [Tv]::Area($dashboardId))); $i++) { Start-Sleep 1 }
            Exit-Meeting
            if (-not $zonesOn -and [Tv]::Area($tvId)) { Start-Zones }
            if (-not $dashboardOn -and [Tv]::Area($dashboardId)) { Start-Dashboard }
        }
    }
    $result = "zones=$([bool](Get-Process PowerToys.FancyZones -ErrorAction SilentlyContinue)) dashboard=$([Tv]::Dashboard() -ne [IntPtr]::Zero)"
    [IO.File]::AppendAllText($log, "$(Get-Date -Format s) $Mode ok $result`n")
    $result
} catch {
    [IO.File]::AppendAllText($log, "$(Get-Date -Format s) $Mode FAILED $($_.Exception.Message)`n")
    if ($env:TV_NO_POPUP -or $Mode -in 'start', 'fix', 'meeting-start', 'meeting-end') { throw }
    Add-Type -AssemblyName System.Windows.Forms
    [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'TV mode')
    exit 1
} finally { $lock.ReleaseMutex() }
