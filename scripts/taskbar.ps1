param(
    [string]$Name = '',
    [switch]$Toggle
)
$ErrorActionPreference = 'Stop'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
. (Join-Path $PSScriptRoot 'taskbar-lib.ps1')

if ($Name) {
    $r = Invoke-TaskbarClick -NameLike $Name -Toggle:$Toggle
    @{ ok = $true; action = 'taskbar_click'; name = $r.Name; x = $r.CenterX; y = $r.CenterY; monitor = $r.Monitor; skipped = $r.Skipped; reason = $r.Reason } | ConvertTo-Json -Compress
    return
}

$buttons = @()
foreach ($b in (Get-TaskbarButton)) {
    $buttons += [pscustomobject]@{ id = $b.Id; name = $b.Name; x = $b.X; y = $b.Y; width = $b.Width; height = $b.Height; centerX = $b.CenterX; centerY = $b.CenterY; monitor = $b.Monitor }
}
@{ ok = $true; action = 'taskbar'; count = $buttons.Count; buttons = $buttons } | ConvertTo-Json -Depth 5 -Compress
