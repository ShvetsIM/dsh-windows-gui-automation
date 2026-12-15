param(
    [Parameter(Mandatory)][int]$X,
    [Parameter(Mandatory)][int]$Y,
    [switch]$Instant,
    [int]$DurationMs = 0
)
$ErrorActionPreference = 'Stop'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
. (Join-Path $PSScriptRoot 'gui.ps1')
if ($Instant) {
    Move-Cursor -X $X -Y $Y -Instant
} else {
    Move-Cursor -X $X -Y $Y -DurationMs $DurationMs
}
$p = Get-CursorPosition
@{ ok = $true; action = 'move'; x = $p.X; y = $p.Y; instant = [bool]$Instant } | ConvertTo-Json -Compress
