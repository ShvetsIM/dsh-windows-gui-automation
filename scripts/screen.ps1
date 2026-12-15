# Requires -Version 5.1
# Screen capture helpers. Dot-source:  . .\gui\screen.ps1

if (-not ('GuiScreen' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Windows.Forms;

public static class GuiScreen
{
    public static Rectangle VirtualBounds()
    {
        return SystemInformation.VirtualScreen;
    }

    public static Bitmap Capture()
    {
        Rectangle b = VirtualBounds();
        var bmp = new Bitmap(b.Width, b.Height, PixelFormat.Format24bppRgb);
        using (var g = Graphics.FromImage(bmp))
        {
            g.CopyFromScreen(b.X, b.Y, 0, 0, bmp.Size, CopyPixelOperation.SourceCopy);
        }
        return bmp;
    }

    public static Bitmap CaptureRegion(int x, int y, int w, int h)
    {
        var bmp = new Bitmap(w, h, PixelFormat.Format24bppRgb);
        using (var g = Graphics.FromImage(bmp))
        {
            g.CopyFromScreen(x, y, 0, 0, bmp.Size, CopyPixelOperation.SourceCopy);
        }
        return bmp;
    }

    public static void Save(Bitmap bmp, string path)
    {
        bmp.Save(path, ImageFormat.Png);
    }
}
'@
}
Add-Type -AssemblyName System.Drawing

function Get-ScreenBounds {
    $r = [System.Windows.Forms.SystemInformation]::VirtualScreen
    [pscustomobject]@{ X = $r.X; Y = $r.Y; Width = $r.Width; Height = $r.Height }
}

function Save-Screen {
    param(
        [Parameter(Mandatory)][string]$Path,
        [int]$X = [int]::MinValue,
        [int]$Y = [int]::MinValue,
        [int]$Width = 0,
        [int]$Height = 0
    )
    $b = Get-ScreenBounds
    if ($X -eq [int]::MinValue) { $X = $b.X }
    if ($Y -eq [int]::MinValue) { $Y = $b.Y }
    if ($Width -le 0) { $Width = $b.Width }
    if ($Height -le 0) { $Height = $b.Height }
    $bmp = [GuiScreen]::CaptureRegion($X, $Y, $Width, $Height)
    try { [GuiScreen]::Save($bmp, $Path) } finally { $bmp.Dispose() }
    [pscustomobject]@{ Path = $Path; X = $X; Y = $Y; Width = $Width; Height = $Height }
}

function Save-ImageRegion {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Out,
        [Parameter(Mandatory)][int]$X,
        [Parameter(Mandatory)][int]$Y,
        [Parameter(Mandatory)][int]$Width,
        [Parameter(Mandatory)][int]$Height
    )
    $src = [System.Drawing.Image]::FromFile((Resolve-Path $Source).Path)
    try {
        $crop = New-Object System.Drawing.Bitmap $Width, $Height
        $g = [System.Drawing.Graphics]::FromImage($crop)
        $dst = New-Object System.Drawing.Rectangle 0, 0, $Width, $Height
        $srcRect = New-Object System.Drawing.Rectangle $X, $Y, $Width, $Height
        $g.DrawImage($src, $dst, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
        $g.Dispose()
        $crop.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
        $crop.Dispose()
    } finally { $src.Dispose() }
    [pscustomobject]@{ Path = $Out; X = $X; Y = $Y; Width = $Width; Height = $Height }
}

function Open-ImageFile {
    param([Parameter(Mandatory)][string]$Path)
    [System.Drawing.Image]::FromFile((Resolve-Path $Path).Path)
}
