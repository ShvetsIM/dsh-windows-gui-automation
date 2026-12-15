# Requires -Version 5.1
# Session context usage / budget (reads the DSH session projection cache).
param([string]$SessionId = '')

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$base = Join-Path $env:USERPROFILE '.dsh\storages\session_projcache\sessions'
if (-not (Test-Path $base)) { @{ ok = $false; action = 'context'; error = "no session cache at $base" } | ConvertTo-Json -Compress; return }

if ($SessionId) {
    $file = Join-Path $base ("session-$SessionId.json")
} else {
    $file = (Get-ChildItem $base -Filter '*.json' | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
}
if (-not (Test-Path $file)) { @{ ok = $false; action = 'context'; error = 'session file not found' } | ConvertTo-Json -Compress; return }

$j = Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json
$rows = $j.record.rows
$cp = $rows.contextPressure.val
$cb = $rows.contextBreakdown.val
$tu = $rows.tokenUsage.val
$ss = $rows.sessionStats.val

$window = [int64]$cp.contextWindow
$used = [int64]$cp.surfaceTokens
$free = $window - $used
$pct = { param($a, $b) if ($b -gt 0) { [math]::Round(100.0 * $a / $b, 1) } else { 0 } }
$press = [int64]$cp.pressureTokens
$pressFree = $window - $press

$out = [ordered]@{
    ok = $true
    action = 'context'
    session = ([System.IO.Path]::GetFileNameWithoutExtension($file) -replace '^session-', '')
    seq = [int]$rows.contextPressure.seq
    turn = [int]$ss.turns
    steps = [int]$ss.steps
    contextWindow = $window
    used = $used
    free = $free
    usedPct = & $pct $used $window
    freePct = & $pct $free $window
    pressure = $press
    pressurePct = & $pct $press $window
    pressureFree = $pressFree
    pressureFreePct = & $pct $pressFree $window
    systemTokens = [int]$cb.breakdown.systemTokens
    toolsTokens = [int]$cb.breakdown.toolsTokens
    messageTokens = [int]$cb.breakdown.messageTokens
    inputTokens = [int64]$tu.totals.uncachedInputTokens
    outputTokens = [int64]$tu.totals.outputTokens
    cacheReadTokens = [int64]$tu.totals.cacheReadTokens
}
$out | ConvertTo-Json -Compress
