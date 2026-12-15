param(
    [Parameter(Mandatory)][string]$Key
)
$ErrorActionPreference = 'Stop'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
. (Join-Path $PSScriptRoot 'gui.ps1')
Send-Key -Key $Key
@{ ok = $true; action = 'key'; key = $Key } | ConvertTo-Json -Compress
