param(
    [string]$Out = '',
    [int]$X = -2147483648,
    [int]$Y = -2147483648,
    [int]$Width = 0,
    [int]$Height = 0
)
$ErrorActionPreference = 'Stop'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
. (Join-Path $PSScriptRoot 'gui.ps1')
if (-not $Out) {
    $dir = Join-Path $env:TEMP 'dsh-gui'
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $Out = Join-Path $dir ("shot-{0}.png" -f (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
}
$parent = Split-Path -Parent $Out
if ($parent -and -not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
$r = Save-Screen -Path $Out -X $X -Y $Y -Width $Width -Height $Height
@{ ok = $true; action = 'screenshot'; path = $r.Path; x = $r.X; y = $r.Y; width = $r.Width; height = $r.Height } | ConvertTo-Json -Compress
