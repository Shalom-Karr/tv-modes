# Sets the TV's refresh rate. Windows often picks 30 Hz for a TV, which makes the mouse feel slow
param([Parameter(Mandatory)][ValidatePattern('^\w{4,}$')][string]$Id, [ValidateRange(24,240)][int]$Hz = 60, [switch]$Save)
Add-Type @"
using System; using System.Runtime.InteropServices;
public class TvHz {
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct DD { public int cb; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string Name; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=128)] public string Str; public int Flags; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=128)] public string ID; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=128)] public string Key; }
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct DM { [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string dn; public short sv,dv,size,extra; public int fields,x,y,orient,fixedOut; public short color,duplex,yres,tt,collate; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string form; public short logpix; public int bpp,w,h,flags,freq,a,b,c,d,e,f,g,i; }
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool EnumDisplayDevices(string d,uint n,ref DD x,uint f);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool EnumDisplaySettings(string d,int n,ref DM m);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int ChangeDisplaySettingsEx(string d,ref DM m,IntPtr h,int f,IntPtr l);
 static DM Cur(string n){ var m=new DM(); m.size=(short)Marshal.SizeOf(m); EnumDisplaySettings(n,-1,ref m); return m; }
 public static string Set(string id,int hz,bool save){
  for(uint n=0;;n++){ var a=new DD(); a.cb=Marshal.SizeOf(a); if(!EnumDisplayDevices(null,n,ref a,0)) return id+" is not connected"; if((a.Flags&1)==0) continue;
   var m=new DD(); m.cb=Marshal.SizeOf(m); if(!EnumDisplayDevices(a.Name,0,ref m,1)||!m.ID.Contains(id)) continue;
   var c=Cur(a.Name); int old=c.freq; c.freq=hz; c.fields=0x400000|0x80000|0x100000;
   int t=ChangeDisplaySettingsEx(a.Name,ref c,IntPtr.Zero,2,IntPtr.Zero); if(t!=0) return "Test rejected, nothing changed, code "+t;
   int r=ChangeDisplaySettingsEx(a.Name,ref c,IntPtr.Zero,save?1:0,IntPtr.Zero);
   System.Threading.Thread.Sleep(3000); var z=Cur(a.Name);
   return "result="+r+" was "+old+" Hz, now "+z.w+"x"+z.h+"@"+z.freq+" saved="+save; } } }
"@
[TvHz]::Set($Id,$Hz,$Save.IsPresent)
