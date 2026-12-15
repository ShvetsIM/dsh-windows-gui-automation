# Requires -Version 5.1
# Exact taskbar button rectangles through MSAA (Accelerator/Accessible objects).
# The Windows 10 taskbar does not expose its buttons to UI Automation and draws
# them as one window, so label positions are only a guess; accLocation is not.
# Dot-source after gui.ps1:  . .\gui\taskbar.ps1

if (-not ('TaskbarAccess' -as [type])) {
Add-Type -AssemblyName Accessibility
Add-Type -ReferencedAssemblies Accessibility -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using Accessibility;

public static class TaskbarAccess
{
    [DllImport("oleacc.dll")]
    static extern int AccessibleObjectFromWindow(IntPtr hwnd, uint id, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IAccessible ppv);

    [DllImport("oleacc.dll")]
    static extern int AccessibleChildren(IAccessible paccContainer, int iChildStart, int cChildren, [Out] object[] rgvarChildren, out int pcObtained);

    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    delegate bool EnumProc(IntPtr h, IntPtr l);

    static string Cls(IntPtr h) { var s = new StringBuilder(256); GetClassName(h, s, 256); return s.ToString(); }

    public static List<IntPtr> Lists()
    {
        var result = new List<IntPtr>();
        var tops = new List<IntPtr>();
        EnumWindows((h, l) => { tops.Add(h); return true; }, IntPtr.Zero);
        foreach (var t in tops)
        {
            EnumChildWindows(t, (h, l) => { if (Cls(h) == "MSTaskListWClass") result.Add(h); return true; }, IntPtr.Zero);
        }
        return result;
    }

    public sealed class Item
    {
        public int Id;
        public string Name;
        public string Role;
        public string DefaultAction;
        public int X, Y, Width, Height;
        public IntPtr ListHandle;
    }

    public static List<Item> Buttons(IntPtr listView)
    {
        var result = new List<Item>();
        Guid iid = typeof(IAccessible).GUID;
        IAccessible acc;
        int hr = AccessibleObjectFromWindow(listView, unchecked((uint)0xFFFFFFFC), ref iid, out acc);
        if (hr != 0 || acc == null) return result;
        int count = acc.accChildCount;
        if (count <= 0) return result;
        var children = new object[count];
        int obtained;
        hr = AccessibleChildren(acc, 0, count, children, out obtained);
        if (hr != 0) return result;
        for (int i = 0; i < obtained; i++)
        {
            object ch = children[i];
            if (!(ch is int)) continue;
            int id = (int)ch;
            var item = new Item { Id = id, ListHandle = listView };
            try { item.Name = acc.get_accName(id); } catch { item.Name = ""; }
            try { object r = acc.get_accRole(id); item.Role = r == null ? "" : r.ToString(); } catch { item.Role = ""; }
            try { item.DefaultAction = acc.get_accDefaultAction(id); } catch { item.DefaultAction = ""; }
            try { acc.accLocation(out item.X, out item.Y, out item.Width, out item.Height, id); } catch { }
            result.Add(item);
        }
        return result;
    }
}
'@
}

function Get-TaskbarButton {
    param([string]$NameLike)
    $all = @()
    foreach ($list in [TaskbarAccess]::Lists()) {
        foreach ($b in [TaskbarAccess]::Buttons($list)) {
            if ($b.Width -le 0 -or $b.Height -le 0) { continue }
            $all += [pscustomobject]@{
                Id       = $b.Id
                Name     = $b.Name
                Action   = $b.DefaultAction
                X        = $b.X
                Y        = $b.Y
                Width    = $b.Width
                Height   = $b.Height
                CenterX  = $b.X + [int]($b.Width / 2)
                CenterY  = $b.Y + [int]($b.Height / 2)
                Monitor  = if ($b.X -ge 1920) { 'DISPLAY2' } else { 'DISPLAY1' }
            }
        }
    }
    if ($NameLike) { $all = $all | Where-Object { $_.Name -like "*$NameLike*" } }
    $all
}

# Clicks the centre of the taskbar button whose accessible name matches.
# Clicking the button of the already-active application minimizes it, which is
# almost never what an automation wants; without -Toggle the call reports
# "already active" instead of clicking.
function Invoke-TaskbarClick {
    param(
        [Parameter(Mandatory)][string]$NameLike,
        [int]$Index = 0,
        [switch]$Toggle
    )
    . (Join-Path $PSScriptRoot 'gui.ps1')
    $buttons = @(Get-TaskbarButton -NameLike $NameLike)
    if ($buttons.Count -eq 0) { throw "Invoke-TaskbarClick: no taskbar button matches '$NameLike'" }
    if ($Index -ge $buttons.Count) { throw "Invoke-TaskbarClick: only $($buttons.Count) buttons match '$NameLike'" }
    $b = $buttons[$Index]
    # Accessible names end with "<em dash><count> <localized suffix>"; keep ASCII
    # only, because Windows PowerShell reads BOM-less .ps1 files as ANSI.
    $base = ($b.Name -replace '\s*\u2014\d+.*$', '').Trim()
    $foreground = [GuiNative]::Title([GuiNative]::GetForegroundWindow())
    if (-not $Toggle -and $foreground -eq $base) {
        return [pscustomobject]@{
            Id = $b.Id; Name = $b.Name; CenterX = $b.CenterX; CenterY = $b.CenterY
            Monitor = $b.Monitor; Skipped = $true; Reason = 'already active'; Foreground = $foreground
        }
    }
    Invoke-Click -X $b.CenterX -Y $b.CenterY -NoGuard
    [pscustomobject]@{
        Id = $b.Id; Name = $b.Name; CenterX = $b.CenterX; CenterY = $b.CenterY
        Monitor = $b.Monitor; Skipped = $false; Reason = ''; Foreground = $foreground
    }
}
