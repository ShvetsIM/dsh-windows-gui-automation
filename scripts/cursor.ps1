# Requires -Version 5.1
# Cursor awareness: render the real cursor into screenshots and find it again by image.
# Dot-source after gui.ps1:  . .\gui\cursor.ps1

if (-not ('CursorShape' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class CursorShape
{
    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X; public int Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct CURSORINFO
    {
        public int cbSize;
        public int flags;
        public IntPtr hCursor;
        public POINT ptScreenPos;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct ICONINFO
    {
        public bool fIcon;
        public int xHotspot;
        public int yHotspot;
        public IntPtr hbmMask;
        public IntPtr hbmColor;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct BITMAP
    {
        public int bmType;
        public int bmWidth;
        public int bmHeight;
        public int bmWidthBytes;
        public ushort bmPlanes;
        public ushort bmBitsPixel;
        public IntPtr bmBits;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct BITMAPINFOHEADER
    {
        public uint biSize;
        public int biWidth;
        public int biHeight;
        public ushort biPlanes;
        public ushort biBitCount;
        public uint biCompression;
        public uint biSizeImage;
        public int biXPelsPerMeter;
        public int biYPelsPerMeter;
        public uint biClrUsed;
        public uint biClrImportant;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct BITMAPINFO
    {
        public BITMAPINFOHEADER bmiHeader;
        public uint bmiColors0;
    }

    [DllImport("user32.dll")] static extern bool GetCursorInfo(ref CURSORINFO pci);
    [DllImport("user32.dll")] static extern bool GetIconInfo(IntPtr hIcon, out ICONINFO pii);
    [DllImport("user32.dll")] public static extern bool DrawIconEx(IntPtr hdc, int x, int y, IntPtr hIcon, int cx, int cy, int istep, IntPtr hbr, int flags);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr h);
    [DllImport("gdi32.dll")] static extern int GetObject(IntPtr h, int c, ref BITMAP b);
    [DllImport("gdi32.dll")] static extern int GetDIBits(IntPtr hdc, IntPtr hbm, uint start, uint lines, byte[] bits, ref BITMAPINFO bmi, uint usage);

    public const int DI_NORMAL = 0x0003;

    public static CURSORINFO Info()
    {
        var ci = new CURSORINFO();
        ci.cbSize = Marshal.SizeOf(typeof(CURSORINFO));
        if (!GetCursorInfo(ref ci)) { ci.hCursor = IntPtr.Zero; }
        return ci;
    }

    public static bool Hotspot(out int hotX, out int hotY)
    {
        hotX = 0; hotY = 0;
        var ci = Info();
        if (ci.hCursor == IntPtr.Zero) return false;
        ICONINFO ii;
        if (!GetIconInfo(ci.hCursor, out ii)) return false;
        hotX = ii.xHotspot;
        hotY = ii.yHotspot;
        if (ii.hbmColor != IntPtr.Zero) DeleteObject(ii.hbmColor);
        if (ii.hbmMask != IntPtr.Zero) DeleteObject(ii.hbmMask);
        return true;
    }

    // Returns the cursor as a 32bpp ARGB bitmap plus its hotspot.
    // Icons rarely expose usable per-pixel alpha through GetDIBits, so the shape is
    // recovered by drawing the cursor on black and on white: the pair gives alpha
    // (1 - (white - black)/255) and the unpremultiplied color (black / alpha).
    public static Bitmap Shape(out int hotX, out int hotY)
    {
        hotX = 0; hotY = 0;
        var ci = Info();
        if (ci.hCursor == IntPtr.Zero) return null;

        ICONINFO ii;
        if (!GetIconInfo(ci.hCursor, out ii)) return null;
        try
        {
            hotX = ii.xHotspot;
            hotY = ii.yHotspot;

            int w = 0, h = 0;
            var bm = new BITMAP();
            if (ii.hbmColor != IntPtr.Zero && GetObject(ii.hbmColor, Marshal.SizeOf(typeof(BITMAP)), ref bm) != 0)
            {
                w = bm.bmWidth; h = bm.bmHeight;
            }
            if ((w <= 0 || h <= 0) && ii.hbmMask != IntPtr.Zero && GetObject(ii.hbmMask, Marshal.SizeOf(typeof(BITMAP)), ref bm) != 0)
            {
                w = bm.bmWidth; h = bm.bmHeight / 2;
            }
            if (w <= 0 || h <= 0) return null;

            using (var black = new Bitmap(w, h, PixelFormat.Format32bppArgb))
            using (var white = new Bitmap(w, h, PixelFormat.Format32bppArgb))
            {
                using (var gb = Graphics.FromImage(black))
                {
                    gb.Clear(Color.FromArgb(255, 0, 0, 0));
                    IntPtr hb = gb.GetHdc();
                    try { DrawIconEx(hb, 0, 0, ci.hCursor, 0, 0, 0, IntPtr.Zero, DI_NORMAL); }
                    finally { gb.ReleaseHdc(hb); }
                }
                using (var gw = Graphics.FromImage(white))
                {
                    gw.Clear(Color.FromArgb(255, 255, 255, 255));
                    IntPtr hw = gw.GetHdc();
                    try { DrawIconEx(hw, 0, 0, ci.hCursor, 0, 0, 0, IntPtr.Zero, DI_NORMAL); }
                    finally { gw.ReleaseHdc(hw); }
                }

                byte[] pb = ReadPixels(black, w, h);
                byte[] pw = ReadPixels(white, w, h);
                var outBmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
                var data = outBmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                var res = new byte[w * h * 4];
                for (int i = 0; i < res.Length; i += 4)
                {
                    double a = 0;
                    for (int c = 0; c < 3; c++)
                    {
                        a += 1.0 - (pw[i + c] - pb[i + c]) / 255.0;
                    }
                    a /= 3.0;
                    if (a < 0) a = 0;
                    if (a > 1) a = 1;
                    for (int c = 0; c < 3; c++)
                    {
                        double color = a > 0.02 ? pb[i + c] / a : 0;
                        if (color > 255) color = 255;
                        res[i + c] = (byte)color;
                    }
                    res[i + 3] = (byte)Math.Round(a * 255);
                }
                Marshal.Copy(res, 0, data.Scan0, res.Length);
                outBmp.UnlockBits(data);
                return outBmp;
            }
        }
        finally
        {
            if (ii.hbmColor != IntPtr.Zero) DeleteObject(ii.hbmColor);
            if (ii.hbmMask != IntPtr.Zero) DeleteObject(ii.hbmMask);
        }
    }

    static byte[] ReadPixels(Bitmap bmp, int w, int h)
    {
        var data = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        var buf = new byte[w * h * 4];
        Marshal.Copy(data.Scan0, buf, 0, buf.Length);
        bmp.UnlockBits(data);
        return buf;
    }
}
'@
}

function Get-CursorShape {
    $hx = 0; $hy = 0
    $bmp = [CursorShape]::Shape([ref]$hx, [ref]$hy)
    if (-not $bmp) { return $null }
    [pscustomobject]@{
        Bitmap   = $bmp
        HotspotX = $hx
        HotspotY = $hy
        Width    = $bmp.Width
        Height   = $bmp.Height
    }
}

function Save-ScreenCursor {
    param(
        [Parameter(Mandatory)][string]$Path,
        [int]$X = [int]::MinValue,
        [int]$Y = [int]::MinValue,
        [int]$Width = 0,
        [int]$Height = 0,
        [switch]$Marker
    )
    . (Join-Path $PSScriptRoot 'screen.ps1')
    $b = Get-ScreenBounds
    if ($X -eq [int]::MinValue) { $X = $b.X }
    if ($Y -eq [int]::MinValue) { $Y = $b.Y }
    if ($Width -le 0) { $Width = $b.Width }
    if ($Height -le 0) { $Height = $b.Height }

    $bmp = [GuiScreen]::CaptureRegion($X, $Y, $Width, $Height)
    $ci = [CursorShape]::Info()
    $hx = 0; $hy = 0
    $drawn = $false
    if ($ci.hCursor -ne [IntPtr]::Zero -and [CursorShape]::Hotspot([ref]$hx, [ref]$hy)) {
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $hdc = $g.GetHdc()
        try {
            $dx = $ci.ptScreenPos.X - $hx - $X
            $dy = $ci.ptScreenPos.Y - $hy - $Y
            $drawn = [CursorShape]::DrawIconEx($hdc, $dx, $dy, $ci.hCursor, 0, 0, 0, [IntPtr]::Zero, [CursorShape]::DI_NORMAL)
        } finally {
            $g.ReleaseHdc($hdc)
            $g.Dispose()
        }
        if ($Marker) {
            $img = [System.Drawing.Graphics]::FromImage($bmp)
            try {
                $cx = $ci.ptScreenPos.X - $X
                $cy = $ci.ptScreenPos.Y - $Y
                # Magenta: rare in UI, so the marker is easy to find by color.
                $markerColor = [System.Drawing.Color]::FromArgb(255, 255, 0, 255)
                $pen = New-Object System.Drawing.Pen $markerColor, 2
                $img.DrawEllipse($pen, $cx - 16, $cy - 16, 32, 32)
                $img.DrawLine($pen, $cx - 26, $cy, $cx - 10, $cy)
                $img.DrawLine($pen, $cx + 10, $cy, $cx + 26, $cy)
                $img.DrawLine($pen, $cx, $cy - 26, $cx, $cy - 10)
                $img.DrawLine($pen, $cx, $cy + 10, $cx, $cy + 26)
                $font = New-Object System.Drawing.Font "Consolas", 16, ([System.Drawing.FontStyle]::Bold)
                $brush = New-Object System.Drawing.SolidBrush $markerColor
                $text = "$($ci.ptScreenPos.X),$($ci.ptScreenPos.Y)"
                $pos = New-Object System.Drawing.PointF ($cx + 30), ($cy + 22)
                $img.DrawString($text, $font, $brush, $pos)
                $font.Dispose(); $brush.Dispose(); $pen.Dispose()
            } finally { $img.Dispose() }
        }
    }
    $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    $result = [pscustomobject]@{
        Path         = $Path
        CursorX      = $ci.ptScreenPos.X
        CursorY      = $ci.ptScreenPos.Y
        CursorDrawn  = [bool]$drawn
        CursorFlags  = $ci.flags
        Region       = "$X,$Y ${Width}x${Height}"
    }
    $bmp.Dispose()
    $result
}

function Find-CursorMarker {
    param(
        [Parameter(Mandatory)][string]$Screenshot,
        [int]$Tolerance = 40,
        [int]$Limit = 3
    )
    if (-not (Test-Path $Screenshot)) { throw "Find-CursorMarker: screenshot not found: $Screenshot" }
    $py = $null
    if (Get-Command Get-GuiPython -ErrorAction SilentlyContinue) { $py = Get-GuiPython }
    if (-not $py) {
        $cand = Join-Path $env:USERPROFILE '.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe'
        if (Test-Path $cand) { $py = $cand } else { $py = (Get-Command python).Source }
    }
    $raw = & $py (Join-Path $PSScriptRoot 'find_marker.py') --image $Screenshot --tolerance $Tolerance --limit $Limit 2>&1
    $json = ($raw | Where-Object { $_ -is [string] -and $_.TrimStart().StartsWith('{') }) | Select-Object -Last 1
    if (-not $json) { throw "Find-CursorMarker: marker finder produced no JSON: $raw" }
    $parsed = $json | ConvertFrom-Json
    $bounds = Get-ScreenBounds
    foreach ($m in $parsed.markers) {
        [pscustomobject]@{
            X       = [int]$m.x + $bounds.X
            Y       = [int]$m.y + $bounds.Y
            Score   = $null
            Pixels  = [int]$m.pixels
            Method  = 'marker'
        }
    }
}

function Find-CursorOnScreenshot {
    param(
        [Parameter(Mandatory)][string]$Screenshot,
        [double]$Threshold = 0.6,
        [int]$Limit = 3,
        [switch]$NoMarkerFallback
    )
    if (-not (Test-Path $Screenshot)) { throw "Find-CursorOnScreenshot: screenshot not found: $Screenshot" }
    $shape = Get-CursorShape

    $py = $null
    if (Get-Command Get-GuiPython -ErrorAction SilentlyContinue) { $py = Get-GuiPython }
    if (-not $py) {
        $cand = Join-Path $env:USERPROFILE '.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe'
        if (Test-Path $cand) { $py = $cand } else { $py = (Get-Command python).Source }
    }

    if ($shape) {
        $tmpDir = Join-Path $PSScriptRoot '.tmp'
        if (-not (Test-Path $tmpDir)) { New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null }
        $tpl = Join-Path $tmpDir ("cursor_tpl_" + [guid]::NewGuid().ToString('N') + ".png")
        try {
            $shape.Bitmap.Save($tpl, [System.Drawing.Imaging.ImageFormat]::Png)
            $raw = & $py (Join-Path $PSScriptRoot 'match.py') --haystack $Screenshot --template $tpl --masked --threshold $Threshold --limit $Limit 2>&1
            $json = ($raw | Where-Object { $_ -is [string] -and $_.TrimStart().StartsWith('{') }) | Select-Object -Last 1
            if ($json) {
                $parsed = $json | ConvertFrom-Json
                $bounds = Get-ScreenBounds
                $out = @()
                foreach ($m in $parsed.matches) {
                    $out += [pscustomobject]@{
                        X      = [int]$m.x + $bounds.X + $shape.HotspotX
                        Y      = [int]$m.y + $bounds.Y + $shape.HotspotY
                        Score  = [double]$m.score
                        Pixels = $null
                        Method = 'shape'
                    }
                }
                if ($out.Count -gt 0) { return $out }
            }
        } finally {
            if (Test-Path $tpl) { Remove-Item $tpl -Force -ErrorAction SilentlyContinue }
        }
    }

    if (-not $NoMarkerFallback) {
        $markers = @(Find-CursorMarker -Screenshot $Screenshot)
        if ($markers.Count -gt 0) { return $markers }
    }
    @()
}
