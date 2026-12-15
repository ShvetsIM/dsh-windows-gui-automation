param(
    [Parameter(Mandatory)][string]$Template,
    [double]$Threshold = 0.8,
    [string]$Scales = '1.0',
    [int]$Limit = 5
)
$ErrorActionPreference = 'Stop'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
. (Join-Path $PSScriptRoot 'gui.ps1')
$scaleValues = @($Scales.Split(',') | ForEach-Object { [double]$_.Trim() })
$shot = New-GuiScreenshot
$matches = @()
foreach ($m in (Find-GuiImage -Template $Template -Screenshot $shot -Threshold $Threshold -Scales $scaleValues -Limit $Limit)) {
    $matches += [pscustomobject]@{ x = $m.X; y = $m.Y; width = $m.Width; height = $m.Height; centerX = $m.CenterX; centerY = $m.CenterY; score = $m.Score; scale = $m.Scale }
}
@{ ok = $true; action = 'find_image'; template = $Template; screenshot = $shot; count = $matches.Count; matches = $matches } | ConvertTo-Json -Depth 5 -Compress
