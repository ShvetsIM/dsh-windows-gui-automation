param(
    [string]$TitleLike = ''
)
$ErrorActionPreference = 'Stop'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
. (Join-Path $PSScriptRoot 'gui.ps1')
Add-Type -TypeDefinition @'
using System;using System.Runtime.InteropServices;
public class DwmCloak{
 [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int attr, out int value, int size);
 public static int Get(IntPtr h){ int c = 0; DwmGetWindowAttribute(h, 14, out c, 4); return c; }
}
'@ -ErrorAction SilentlyContinue
$list = @()
foreach ($w in (Get-GuiWindows -TitleLike $TitleLike)) {
    $list += [pscustomobject]@{
        handle = [int64]$w.Handle
        pid = $w.Pid
        title = $w.Title
        class = $w.Class
        x = $w.X; y = $w.Y; width = $w.Width; height = $w.Height
        iconic = [bool]$w.Iconic
        cloaked = [DwmCloak]::Get($w.Handle)
    }
}
@{ ok = $true; action = 'windows'; count = $list.Count; windows = $list } | ConvertTo-Json -Depth 5 -Compress
