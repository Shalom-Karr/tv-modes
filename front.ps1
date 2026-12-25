# Brings a window to the front
param([Parameter(Mandatory)][IntPtr]$Window)
$ErrorActionPreference = 'Stop'
Add-Type 'using System;using System.Runtime.InteropServices;public static class Front{[DllImport("user32.dll")]public static extern bool SetForegroundWindow(IntPtr h);[DllImport("user32.dll")]public static extern IntPtr GetForegroundWindow();[DllImport("user32.dll")]public static extern bool IsIconic(IntPtr h);[DllImport("user32.dll")]public static extern bool ShowWindow(IntPtr h,int c);[DllImport("user32.dll")]public static extern void keybd_event(byte k,byte s,uint f,UIntPtr e);}'
$h = $Window
if ([Front]::IsIconic($h)) { [void][Front]::ShowWindow($h, 9) }
# Windows lets a background program change the front window only right after a key press. F24 does nothing in any program
[Front]::keybd_event(0x87, 0, 0, [UIntPtr]::Zero); [Front]::keybd_event(0x87, 0, 2, [UIntPtr]::Zero)
[void][Front]::SetForegroundWindow($h)
Start-Sleep -Milliseconds 200
if ([Front]::GetForegroundWindow() -ne $h) { exit 3 }
