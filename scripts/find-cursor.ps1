param(
    [Parameter(Mandatory)][string]$Screenshot,
    [double]$Threshold = 0.6
)
$ErrorActionPreference = 'Stop'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
. (Join-Path $PSScriptRoot 'gui.ps1')
$found = @()
foreach ($m in (Find-CursorOnScreenshot -Screenshot $Screenshot -Threshold $Threshold)) {
    $found += [pscustomobject]@{ x = $m.X; y = $m.Y; score = $m.Score; method = $m.Method; pixels = $m.Pixels }
}
@{ ok = $true; action = 'find_cursor'; screenshot = $Screenshot; count = $found.Count; matches = $found } | ConvertTo-Json -Depth 5 -Compress
