param(
    [Parameter(Mandatory)][string]$Text,
    [int]$DelayMs = 10
)
$ErrorActionPreference = 'Stop'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
. (Join-Path $PSScriptRoot 'gui.ps1')
Send-Text -Text $Text -DelayMs $DelayMs
@{ ok = $true; action = 'type'; length = $Text.Length } | ConvertTo-Json -Compress
