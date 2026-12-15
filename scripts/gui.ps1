# Requires -Version 5.1
# Entry point for GUI automation: dot-source this file.
#   . .\gui\gui.ps1
# Then use: Save-Screen, Find-GuiImage, Invoke-GuiClickImage, Invoke-Click,
#           Send-Text, Send-Key, Get-GuiWindows, Find-UiElement, Invoke-UiElement.

# The host reads stdout as UTF-8; PowerShell defaults to the OEM code page.
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

. (Join-Path $PSScriptRoot 'input.ps1')
. (Join-Path $PSScriptRoot 'screen.ps1')
. (Join-Path $PSScriptRoot 'win_capture.ps1')
. (Join-Path $PSScriptRoot 'uia.ps1')
. (Join-Path $PSScriptRoot 'cursor.ps1')

$script:GuiTempDir = Join-Path $PSScriptRoot '.tmp'
if (-not (Test-Path $script:GuiTempDir)) { New-Item -ItemType Directory -Path $script:GuiTempDir -Force | Out-Null }

function Get-GuiPython {
    $candidates = @(
        @($env:DSH_PYTHON),
        (Join-Path $env:USERPROFILE '.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe')
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
    $first = @($candidates) | Select-Object -First 1
    if ($first) { return [string]$first }
    $cmd = Get-Command python -ErrorAction SilentlyContinue
    if ($cmd) { return [string]$cmd.Source }
    throw "Get-GuiPython: python not found (set DSH_PYTHON)"
}

function New-GuiScreenshot {
    param([string]$Path)
    if (-not $Path) { $Path = Join-Path $script:GuiTempDir ("shot_" + [guid]::NewGuid().ToString('N') + ".png") }
    Save-Screen -Path $Path | Out-Null
    $Path
}

function Find-GuiImage {
    param(
        [Parameter(Mandatory)][string]$Template,
        [string]$Screenshot,
        [double]$Threshold = 0.8,
        [double[]]$Scales = @(1.0),
        [int]$Limit = 5
    )
    if (-not (Test-Path $Template)) { throw "Find-GuiImage: template not found: $Template" }
    $captured = $false
    if (-not $Screenshot) { $Screenshot = New-GuiScreenshot; $captured = $true }
    $bounds = Get-ScreenBounds
    $py = Get-GuiPython
    $matchPy = Join-Path $PSScriptRoot 'match.py'
    $raw = & $py $matchPy --haystack $Screenshot --template $Template --threshold $Threshold --scales ($Scales -join ',') --limit $Limit 2>&1
    $jsonText = ($raw | Where-Object { $_ -is [string] -and $_.TrimStart().StartsWith('{') }) | Select-Object -Last 1
    if (-not $jsonText) { throw "Find-GuiImage: matcher produced no JSON: $raw" }
    $parsed = $jsonText | ConvertFrom-Json
    $matches = @()
    foreach ($m in $parsed.matches) {
        $matches += [pscustomobject]@{
            X = [int]$m.x + $bounds.X
            Y = [int]$m.y + $bounds.Y
            Width = [int]$m.w
            Height = [int]$m.h
            CenterX = [int]$m.cx + $bounds.X
            CenterY = [int]$m.cy + $bounds.Y
            Score = [double]$m.score
            Scale = [double]$m.scale
        }
    }
    if ($captured -and -not $matches) { $Screenshot }
    $matches
}

function Wait-GuiImage {
    param(
        [Parameter(Mandatory)][string]$Template,
        [double]$Threshold = 0.8,
        [int]$TimeoutSec = 10,
        [int]$IntervalMs = 400,
        [double[]]$Scales = @(1.0)
    )
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    do {
        $m = @(Find-GuiImage -Template $Template -Threshold $Threshold -Scales $Scales -Limit 1)
        if ($m.Count -gt 0 -and $m[0]) { return $m[0] }
        Start-Sleep -Milliseconds $IntervalMs
    } while ((Get-Date) -lt $deadline)
    $null
}

function Invoke-GuiClickImage {
    param(
        [Parameter(Mandatory)][string]$Template,
        [double]$Threshold = 0.8,
        [ValidateSet('Left', 'Right', 'Middle')][string]$Button = 'Left',
        [int]$Count = 1,
        [int]$TimeoutSec = 0,
        [double[]]$Scales = @(1.0),
        [switch]$DryRun
    )
    $match = $null
    if ($TimeoutSec -gt 0) { $match = Wait-GuiImage -Template $Template -Threshold $Threshold -TimeoutSec $TimeoutSec -Scales $Scales }
    else {
        $all = @(Find-GuiImage -Template $Template -Threshold $Threshold -Scales $Scales -Limit 1)
        if ($all.Count -gt 0) { $match = $all[0] }
    }
    if (-not $match) { throw "Invoke-GuiClickImage: '$Template' not found on screen (threshold $Threshold)" }
    if (-not $DryRun) {
        Invoke-Click -X $match.CenterX -Y $match.CenterY -Button $Button -Count $Count
    }
    $match
}

function New-GuiTemplate {
    param(
        [Parameter(Mandatory)][string]$Out,
        [Parameter(Mandatory)][int]$X,
        [Parameter(Mandatory)][int]$Y,
        [Parameter(Mandatory)][int]$Width,
        [Parameter(Mandatory)][int]$Height,
        [string]$Screenshot
    )
    if (-not $Screenshot) { $Screenshot = New-GuiScreenshot }
    $bounds = Get-ScreenBounds
    Save-ImageRegion -Source $Screenshot -Out $Out -X ($X - $bounds.X) -Y ($Y - $bounds.Y) -Width $Width -Height $Height | Out-Null
    Get-Item $Out | Select-Object FullName, Length
}
