# Requires -Version 5.1
# Read and move desktop icon positions through the shell's SysListView32.
# Dot-source: . .\gui\desktop_icons.ps1

if (-not ('DesktopIcons' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class DesktopIcons
{
    const uint LVM_FIRST = 0x1000;
    const uint LVM_GETITEMCOUNT = LVM_FIRST + 4;
    const uint LVM_GETITEMPOSITION = LVM_FIRST + 16;
    const uint LVM_SETITEMPOSITION = LVM_FIRST + 15;
    const uint LVM_GETITEMTEXTW = LVM_FIRST + 115;
    const uint LVIF_TEXT = 0x0001;

    const uint PROCESS_VM_OPERATION = 0x0008;
    const uint PROCESS_VM_READ = 0x0010;
    const uint PROCESS_VM_WRITE = 0x0020;
    const uint PROCESS_QUERY_INFORMATION = 0x0400;

    [StructLayout(LayoutKind.Sequential)]
    struct LVITEMW
    {
        public uint mask;
        public int iItem;
        public int iSubItem;
        public uint state;
        public uint stateMask;
        public IntPtr pszText;
        public int cchTextMax;
        public int iImage;
        public IntPtr lParam;
        public int iIndent;
        public int iGroupId;
        public uint cColumns;
        public IntPtr puColumns;
        public IntPtr piColFmt;
        public int iGroup;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct POINT { public int X; public int Y; }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern IntPtr SendMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);

    [DllImport("user32.dll")]
    static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool CloseHandle(IntPtr h);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr VirtualAllocEx(IntPtr proc, IntPtr addr, IntPtr size, uint type, uint protect);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool VirtualFreeEx(IntPtr proc, IntPtr addr, IntPtr size, uint type);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool WriteProcessMemory(IntPtr proc, IntPtr addr, byte[] buf, IntPtr size, out IntPtr written);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool ReadProcessMemory(IntPtr proc, IntPtr addr, byte[] buf, IntPtr size, out IntPtr read);

    public sealed class IconInfo
    {
        public int Index;
        public string Name;
        public int X;
        public int Y;
    }

    public static List<IconInfo> GetIcons(IntPtr listView)
    {
        uint pid;
        GetWindowThreadProcessId(listView, out pid);
        IntPtr proc = OpenProcess(PROCESS_VM_OPERATION | PROCESS_VM_READ | PROCESS_VM_WRITE | PROCESS_QUERY_INFORMATION, false, pid);
        if (proc == IntPtr.Zero) throw new Exception("OpenProcess failed: " + Marshal.GetLastWin32Error());

        IntPtr remoteText = IntPtr.Zero;
        IntPtr remoteStruct = IntPtr.Zero;
        IntPtr remotePoint = IntPtr.Zero;
        try
        {
            remoteText = VirtualAllocEx(proc, IntPtr.Zero, (IntPtr)1024, 0x3000, 0x04);
            remoteStruct = VirtualAllocEx(proc, IntPtr.Zero, (IntPtr)Marshal.SizeOf(typeof(LVITEMW)), 0x3000, 0x04);
            remotePoint = VirtualAllocEx(proc, IntPtr.Zero, (IntPtr)Marshal.SizeOf(typeof(POINT)), 0x3000, 0x04);
            if (remoteText == IntPtr.Zero || remoteStruct == IntPtr.Zero || remotePoint == IntPtr.Zero)
                throw new Exception("VirtualAllocEx failed");

            int count = (int)SendMessage(listView, LVM_GETITEMCOUNT, IntPtr.Zero, IntPtr.Zero);
            var list = new List<IconInfo>(count);
            IntPtr written;
            for (int i = 0; i < count; i++)
            {
                var item = new LVITEMW();
                item.mask = LVIF_TEXT;
                item.iItem = i;
                item.iSubItem = 0;
                item.pszText = remoteText;
                item.cchTextMax = 512;

                int size = Marshal.SizeOf(typeof(LVITEMW));
                byte[] itemBuf = new byte[size];
                IntPtr p = Marshal.AllocHGlobal(size);
                Marshal.StructureToPtr(item, p, false);
                Marshal.Copy(p, itemBuf, 0, size);
                Marshal.FreeHGlobal(p);
                WriteProcessMemory(proc, remoteStruct, itemBuf, (IntPtr)size, out written);

                SendMessage(listView, LVM_GETITEMTEXTW, (IntPtr)i, remoteStruct);

                byte[] textBuf = new byte[1024];
                IntPtr read;
                ReadProcessMemory(proc, remoteText, textBuf, (IntPtr)1024, out read);
                string name = Encoding.Unicode.GetString(textBuf).Split('\0')[0];

                SendMessage(listView, LVM_GETITEMPOSITION, (IntPtr)i, remotePoint);
                byte[] ptBuf = new byte[Marshal.SizeOf(typeof(POINT))];
                ReadProcessMemory(proc, remotePoint, ptBuf, (IntPtr)ptBuf.Length, out read);
                var pt = new POINT();
                IntPtr pp = Marshal.AllocHGlobal(ptBuf.Length);
                Marshal.Copy(ptBuf, 0, pp, ptBuf.Length);
                pt = (POINT)Marshal.PtrToStructure(pp, typeof(POINT));
                Marshal.FreeHGlobal(pp);

                var info = new IconInfo();
                info.Index = i;
                info.Name = name;
                info.X = pt.X;
                info.Y = pt.Y;
                list.Add(info);
            }
            return list;
        }
        finally
        {
            if (remoteText != IntPtr.Zero) VirtualFreeEx(proc, remoteText, IntPtr.Zero, 0x8000);
            if (remoteStruct != IntPtr.Zero) VirtualFreeEx(proc, remoteStruct, IntPtr.Zero, 0x8000);
            if (remotePoint != IntPtr.Zero) VirtualFreeEx(proc, remotePoint, IntPtr.Zero, 0x8000);
            CloseHandle(proc);
        }
    }

    // Moves the item by list-view index. lParam carries x (low word) and y (high word).
    public static void SetPosition(IntPtr listView, int index, int x, int y)
    {
        IntPtr lParam = (IntPtr)((y << 16) | (x & 0xFFFF));
        SendMessage(listView, LVM_SETITEMPOSITION, (IntPtr)index, lParam);
    }
}
'@
}

function Get-DesktopListView {
    Add-Type -TypeDefinition @'
using System;using System.Text;using System.Collections.Generic;using System.Runtime.InteropServices;
public static class ShellDesktop{
 public delegate bool EnumProc(IntPtr h, IntPtr l);
 [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
 [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
 static string Cls(IntPtr h){ var s=new StringBuilder(256); GetClassName(h,s,256); return s.ToString(); }
 static string Txt(IntPtr h){ var s=new StringBuilder(256); GetWindowText(h,s,256); return s.ToString(); }
 // The desktop list view lives under Progman normally, but "Show desktop"
 // reparents SHELLDLL_DefView into a WorkerW. Search everywhere.
 public static IntPtr ListView(){
   IntPtr result = IntPtr.Zero;
   var tops = new List<IntPtr>();
   EnumWindows((h,l)=>{ tops.Add(h); return true; }, IntPtr.Zero);
   foreach (var top in tops) {
     EnumChildWindows(top, (h,l)=>{
       if (Cls(h) == "SysListView32" && Txt(h) == "FolderView") {
         long n = (long)SendMessage(h, 0x1004, IntPtr.Zero, IntPtr.Zero);
         if (n > 0) result = h;
       }
       return true;
     }, IntPtr.Zero);
   }
   return result;
 }
}
'@ -ErrorAction SilentlyContinue
    [ShellDesktop]::ListView()
}

function Get-DesktopIcon {
    param([IntPtr]$ListView = [IntPtr]::Zero)
    if ($ListView -eq [IntPtr]::Zero) { $ListView = Get-DesktopListView }
    if ($ListView -eq [IntPtr]::Zero) { throw "Get-DesktopIcon: desktop list view not found" }
    [DesktopIcons]::GetIcons($ListView) | ForEach-Object {
        [pscustomobject]@{ Index = $_.Index; Name = $_.Name; X = $_.X; Y = $_.Y }
    }
}

function Set-DesktopIconPosition {
    param(
        [Parameter(Mandatory)][int]$Index,
        [Parameter(Mandatory)][int]$X,
        [Parameter(Mandatory)][int]$Y,
        [IntPtr]$ListView = [IntPtr]::Zero
    )
    if ($ListView -eq [IntPtr]::Zero) { $ListView = Get-DesktopListView }
    [DesktopIcons]::SetPosition($ListView, $Index, $X, $Y)
}
