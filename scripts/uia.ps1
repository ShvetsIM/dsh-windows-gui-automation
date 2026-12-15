# Requires -Version 5.1
# UI Automation helpers for classic Win32 apps. Dot-source:  . .\gui\uia.ps1

Add-Type -AssemblyName UIAutomationClient -ErrorAction Stop
Add-Type -AssemblyName UIAutomationTypes -ErrorAction Stop

function Get-UiRoot {
    [System.Windows.Automation.AutomationElement]::RootElement
}

function Get-UiWindow {
    param([Parameter(Mandatory)][IntPtr]$Handle)
    [System.Windows.Automation.AutomationElement]::FromHandle($Handle)
}

function ConvertTo-UiRect {
    param($Element)
    $r = $Element.Current.BoundingRectangle
    if ([double]::IsInfinity($r.X) -or [double]::IsInfinity($r.Y) -or [double]::IsInfinity($r.Width)) {
        return $null
    }
    [pscustomobject]@{ X = [int]$r.X; Y = [int]$r.Y; Width = [int]$r.Width; Height = [int]$r.Height }
}

function Find-UiElement {
    param(
        [Parameter(Mandatory)][IntPtr]$Handle,
        [string]$Name,
        [string]$AutomationId,
        [string]$ControlType,
        [int]$TimeoutSec = 5
    )
    $el = Get-UiWindow -Handle $Handle
    if (-not $el) { throw "Find-UiElement: window handle $Handle is not a UI Automation element" }
    $conds = @()
    if ($Name) { $conds += New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $Name) }
    if ($AutomationId) { $conds += New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::AutomationIdProperty, $AutomationId) }
    if ($ControlType) {
        $ct = [System.Windows.Automation.ControlType]::$ControlType
        $conds += New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, $ct)
    }
    $cond = if ($conds.Count -eq 0) { [System.Windows.Automation.Condition]::TrueCondition }
            elseif ($conds.Count -eq 1) { $conds[0] }
            else { New-Object System.Windows.Automation.AndCondition($conds[0], $conds[1]) }

    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    do {
        $found = $el.FindAll([System.Windows.Automation.TreeScope]::Descendants, $cond)
        if ($found.Count -gt 0) { return $found[0] }
        Start-Sleep -Milliseconds 200
    } while ((Get-Date) -lt $deadline)
    $null
}

function Get-UiText {
    param([Parameter(Mandatory)]$Element)
    $name = $Element.Current.Name
    $value = $null
    $vp = $null
    if ($Element.TryGetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern, [ref]$vp)) {
        $value = $vp.Current.Value
    }
    [pscustomobject]@{ Name = $name; Value = $value }
}

function Invoke-UiElement {
    param([Parameter(Mandatory)]$Element, [switch]$PreferMouse)
    if (-not $PreferMouse) {
        $inv = $null
        if ($Element.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$inv)) {
            $inv.Invoke(); return 'invoke'
        }
        $tog = $null
        if ($Element.TryGetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern, [ref]$tog)) {
            $tog.Toggle(); return 'toggle'
        }
        $sel = $null
        if ($Element.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$sel)) {
            $sel.Select(); return 'select'
        }
    }
    $rect = ConvertTo-UiRect -Element $Element
    if (-not $rect) { throw "Invoke-UiElement: element offscreen and exposes no invoke pattern" }
    $cx = $rect.X + [int]($rect.Width / 2)
    $cy = $rect.Y + [int]($rect.Height / 2)
    . (Join-Path $PSScriptRoot 'input.ps1')
    Invoke-Click -X $cx -Y $cy
    'mouse'
}

function Set-UiValue {
    param([Parameter(Mandatory)]$Element, [Parameter(Mandatory)][string]$Value)
    $vp = $null
    if (-not $Element.TryGetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern, [ref]$vp)) {
        throw "Set-UiValue: element exposes no ValuePattern"
    }
    $vp.SetValue($Value)
}

function Get-UiTree {
    param([Parameter(Mandatory)][IntPtr]$Handle, [int]$MaxDepth = 4)
    $el = Get-UiWindow -Handle $Handle
    $walker = [System.Windows.Automation.TreeWalker]::RawViewWalker
    $script:uiDump = @()
    function Walk($e, $depth) {
        if ($depth -gt $MaxDepth) { return }
        $c = $e.Current
        $rect = ConvertTo-UiRect -Element $e
        $rs = if ($rect) { "{0},{1} {2}x{3}" -f $rect.X, $rect.Y, $rect.Width, $rect.Height } else { 'offscreen' }
        $script:uiDump += ("  " * $depth) + ("{0} name='{1}' id='{2}' rect={3}" -f $c.ControlType.ProgrammaticName, $c.Name, $c.AutomationId, $rs)
        $ch = $walker.GetFirstChild($e)
        while ($ch -ne $null) { Walk $ch ($depth + 1); $ch = $walker.GetNextSibling($ch) }
    }
    Walk $el 0
    $script:uiDump
}
