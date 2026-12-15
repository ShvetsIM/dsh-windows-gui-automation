# Requires -Version 5.1
# Window capture that does not depend on what is visible on screen.
# PrintWindow with PW_RENDERFULLCONTENT asks the window to draw itself into a DC,
# which also covers many hardware-accelerated UIs where CopyFromScreen leaves holes.
# Dot-source after screen.ps1:  . .\gui\win_capture.ps1

if (-not ('WindowCapture' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class WindowCapture
{
    public const uint PW_RENDERFULLCONTENT = 0x00000002;

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X; public int Y; }

    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern IntPtr GetWindowDC(IntPtr h);
    [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("gdi32.dll")] public static extern bool BitBlt(IntPtr dst, int x, int y, int w, int h, IntPtr src, int sx, int sy, uint rop);

    // Captures the whole window including non-client area.
    public static Bitmap Capture(IntPtr hwnd, out string method)
    {
        method = "printwindow";
        RECT r;
        if (!GetWindowRect(hwnd, out r)) throw new Exception("GetWindowRect failed");
        int w = r.Right - r.Left;
        int h = r.Bottom - r.Top;
        if (w <= 0 || h <= 0) throw new Exception("window has empty size: " + w + "x" + h);

        var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(bmp))
        {
            IntPtr hdc = g.GetHdc();
            bool ok = false;
            try
            {
                ok = PrintWindow(hwnd, hdc, PW_RENDERFULLCONTENT);
            }
            finally
            {
                g.ReleaseHdc(hdc);
            }

            if (!ok)
            {
                method = "bitblt";
                IntPtr wdc = GetWindowDC(hwnd);
                try
                {
                    IntPtr gdc = g.GetHdc();
                    try { BitBlt(gdc, 0, 0, w, h, wdc, 0, 0, 0x00CC0020); }
                    finally { g.ReleaseHdc(gdc); }
                }
                finally { ReleaseDC(hwnd, wdc); }
            }
        }
        return bmp;
    }
}
'@
}

function Save-WindowCapture {
    param(
        [Parameter(Mandatory)][IntPtr]$Handle,
        [Parameter(Mandatory)][string]$Path
    )
    $method = ''
    $bmp = [WindowCapture]::Capture($Handle, [ref]$method)
    $width = $bmp.Width
    $height = $bmp.Height
    try { $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $bmp.Dispose() }
    [pscustomobject]@{
        Path   = $Path
        Method = $method
        Width  = $width
        Height = $height
    }
}

# Framebuffer crop of the window rectangle: always the live pixels, and its
# coordinates match input coordinates one to one. Use this for click targets.
# PrintWindow (Save-WindowCapture) can return an older frame rendered with a
# different layout, so it must not be used to derive click points.
function Save-WindowScreen {
    param(
        [Parameter(Mandatory)][IntPtr]$Handle,
        [Parameter(Mandatory)][string]$Path
    )
    if (-not (Get-Command Get-WindowRectOf -ErrorAction SilentlyContinue)) {
        . (Join-Path $PSScriptRoot 'input.ps1')
    }
    $r = Get-WindowRectOf -Handle $Handle
    if (-not $r) { throw "Save-WindowScreen: cannot read the window rectangle" }
    $b = Get-ScreenBounds
    $x1 = [math]::Max($b.X, $r.X)
    $y1 = [math]::Max($b.Y, $r.Y)
    $x2 = [math]::Min($b.X + $b.Width, $r.X + $r.Width)
    $y2 = [math]::Min($b.Y + $b.Height, $r.Y + $r.Height)
    if ($x2 -le $x1 -or $y2 -le $y1) { throw "Save-WindowScreen: window is outside the visible screen" }
    Save-Screen -Path $Path -X $x1 -Y $y1 -Width ($x2 - $x1) -Height ($y2 - $y1) | Out-Null
    [pscustomobject]@{ Path = $Path; Method = 'framebuffer' }
}
