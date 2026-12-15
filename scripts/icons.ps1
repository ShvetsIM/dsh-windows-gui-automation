param()
$ErrorActionPreference = 'Stop'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
. (Join-Path $PSScriptRoot 'desktop_icons.ps1')
$lv = Get-DesktopListView
$icons = @()
foreach ($i in (Get-DesktopIcon -ListView $lv)) {
    $icons += [pscustomobject]@{ index = $i.Index; name = $i.Name; x = $i.X; y = $i.Y }
}
@{ ok = $true; action = 'icons'; count = $icons.Count; icons = $icons } | ConvertTo-Json -Depth 5 -Compress
