param(
    [Parameter(Mandatory)][int]$X,
    [Parameter(Mandatory)][int]$Y,
    [string]$Button = 'Left',
    [int]$Count = 1,
    [int]$ExpectPid = 0,
    [string]$Class = ''
)
$ErrorActionPreference = 'Stop'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
. (Join-Path $PSScriptRoot 'gui.ps1')
$target = Assert-ClickAllowed -X $X -Y $Y -ExpectPid $ExpectPid -ExpectClass $Class
Invoke-Click -X $X -Y $Y -Button $Button -Count $Count -ExpectPid $ExpectPid -ExpectClass $Class
@{ ok = $true; action = 'click'; x = $X; y = $Y; button = $Button; count = $Count;
   targetPid = $target.Pid; targetClass = $target.Class; targetTitle = $target.Title } | ConvertTo-Json -Compress
