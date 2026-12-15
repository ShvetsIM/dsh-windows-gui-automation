# Requires -Version 5.1
# Input primitives: SendInput-based mouse and keyboard, plus window helpers.
# Dot-source:  . .\gui\input.ps1

if (-not ('GuiNative' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class GuiNative
{
    public const uint MOUSEEVENTF_MOVE       = 0x0001;
    public const uint MOUSEEVENTF_LEFTDOWN   = 0x0002;
    public const uint MOUSEEVENTF_LEFTUP     = 0x0004;
    public const uint MOUSEEVENTF_RIGHTDOWN  = 0x0008;
    public const uint MOUSEEVENTF_RIGHTUP    = 0x0010;
    public const uint MOUSEEVENTF_MIDDLEDOWN = 0x0020;
    public const uint MOUSEEVENTF_MIDDLEUP   = 0x0040;
    public const uint MOUSEEVENTF_WHEEL      = 0x0800;
    public const uint MOUSEEVENTF_ABSOLUTE   = 0x8000;
    public const uint MOUSEEVENTF_VIRTUALDESK = 0x4000;
    public const uint KEYEVENTF_KEYUP        = 0x0002;
    public const uint KEYEVENTF_UNICODE      = 0x0004;

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X; public int Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }

    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSE_INPUT { public uint type; public MOUSEINPUT mi; }

    // SendInput requires every array element to be sizeof(INPUT). On x64 that is
    // 40 bytes: type at 0, then the union at offset 8. Explicit layout keeps the
    // keyboard struct identical in size to the (working) mouse struct.
    [StructLayout(LayoutKind.Explicit, Size = 40)]
    public struct KEY_INPUT
    {
        [FieldOffset(0)] public uint type;
        [FieldOffset(8)] public KEYBDINPUT ki;
    }

    [DllImport("user32.dll", SetLastError = true, EntryPoint = "SendInput")]
    public static extern uint SendInputMouse(uint n, MOUSE_INPUT[] inputs, int size);

    [DllImport("user32.dll", SetLastError = true, EntryPoint = "SendInput")]
    public static extern uint SendInputKey(uint n, KEY_INPUT[] inputs, int size);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool SetCursorPos(int x, int y);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool GetCursorPos(out POINT p);

    [DllImport("user32.dll")] public static extern int GetSystemMetrics(int index);
    [DllImport("winmm.dll")] public static extern uint timeBeginPeriod(uint ms);
    [DllImport("winmm.dll")] public static extern uint timeEndPeriod(uint ms);
    [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint flags);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);

    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);

    public static string Title(IntPtr h) { var sb = new StringBuilder(512); GetWindowText(h, sb, 512); return sb.ToString(); }
    public static string ClassName(IntPtr h) { var sb = new StringBuilder(256); GetClassName(h, sb, 256); return sb.ToString(); }

    public static List<IntPtr> Windows()
    {
        var list = new List<IntPtr>();
        EnumWindows((h, l) => { if (IsWindowVisible(h)) list.Add(h); return true; }, IntPtr.Zero);
        return list;
    }

    // Absolute move in virtual-screen pixels.
    // SetCursorPos is primary: it works on the whole virtual desktop and does not
    // depend on SendInput's absolute-coordinate normalization (which, without
    // MOUSEEVENTF_VIRTUALDESK, is relative to the primary monitor only).
    public static bool MoveTo(int x, int y)
    {
        if (SetCursorPos(x, y)) return true;
        int vx = GetSystemMetrics(76), vy = GetSystemMetrics(77);
        int vw = GetSystemMetrics(78), vh = GetSystemMetrics(79);
        int nx = (int)Math.Round((x - vx) * 65535.0 / Math.Max(1, vw - 1));
        int ny = (int)Math.Round((y - vy) * 65535.0 / Math.Max(1, vh - 1));
        var arr = new MOUSE_INPUT[1];
        arr[0].type = 0;
        arr[0].mi.dx = nx; arr[0].mi.dy = ny;
        arr[0].mi.dwFlags = MOUSEEVENTF_MOVE | MOUSEEVENTF_ABSOLUTE | MOUSEEVENTF_VIRTUALDESK;
        return SendInputMouse(1, arr, Marshal.SizeOf(typeof(MOUSE_INPUT))) == 1;
    }

    public static uint MoveRelative(int dx, int dy)
    {
        var arr = new MOUSE_INPUT[1];
        arr[0].type = 0;
        arr[0].mi.dx = dx; arr[0].mi.dy = dy;
        arr[0].mi.dwFlags = MOUSEEVENTF_MOVE;
        return SendInputMouse(1, arr, Marshal.SizeOf(typeof(MOUSE_INPUT)));
    }

    public static uint Button(uint flag)
    {
        var arr = new MOUSE_INPUT[1];
        arr[0].type = 0;
        arr[0].mi.dwFlags = flag;
        return SendInputMouse(1, arr, Marshal.SizeOf(typeof(MOUSE_INPUT)));
    }

    public static uint Wheel(int delta)
    {
        var arr = new MOUSE_INPUT[1];
        arr[0].type = 0;
        arr[0].mi.dwFlags = MOUSEEVENTF_WHEEL;
        arr[0].mi.mouseData = unchecked((uint)delta);
        return SendInputMouse(1, arr, Marshal.SizeOf(typeof(MOUSE_INPUT)));
    }

    public static uint Key(ushort vk, uint flags)
    {
        var arr = new KEY_INPUT[1];
        arr[0].type = 1;
        arr[0].ki.wVk = vk;
        arr[0].ki.wScan = 0;
        arr[0].ki.dwFlags = flags;
        return SendInputKey(1, arr, Marshal.SizeOf(typeof(KEY_INPUT)));
    }

    public static uint Char(char c)
    {
        var arr = new KEY_INPUT[1];
        arr[0].type = 1;
        arr[0].ki.wVk = 0;
        arr[0].ki.wScan = c;
        arr[0].ki.dwFlags = KEYEVENTF_UNICODE;
        return SendInputKey(1, arr, Marshal.SizeOf(typeof(KEY_INPUT)));
    }

    public static uint CharUp(char c)
    {
        var arr = new KEY_INPUT[1];
        arr[0].type = 1;
        arr[0].ki.wVk = 0;
        arr[0].ki.wScan = c;
        arr[0].ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
        return SendInputKey(1, arr, Marshal.SizeOf(typeof(KEY_INPUT)));
    }
}
'@
}

$script:VkMap = @{
    'ctrl' = 0x11; 'control' = 0x11; 'shift' = 0x10; 'alt' = 0x12; 'win' = 0x5B; 'lwin' = 0x5B
    'enter' = 0x0D; 'return' = 0x0D; 'tab' = 0x09; 'esc' = 0x1B; 'escape' = 0x1B; 'space' = 0x20
    'backspace' = 0x08; 'delete' = 0x2E; 'del' = 0x2E; 'insert' = 0x2D; 'home' = 0x24; 'end' = 0x23
    'pageup' = 0x21; 'pagedown' = 0x22; 'up' = 0x26; 'down' = 0x28; 'left' = 0x25; 'right' = 0x27
    'printscreen' = 0x2C; 'pause' = 0x13; 'capslock' = 0x14; 'numlock' = 0x90; 'scrolllock' = 0x91
    'f1' = 0x70; 'f2' = 0x71; 'f3' = 0x72; 'f4' = 0x73; 'f5' = 0x74; 'f6' = 0x75
    'f7' = 0x76; 'f8' = 0x77; 'f9' = 0x78; 'f10' = 0x79; 'f11' = 0x7A; 'f12' = 0x7B
    'a' = 0x41; 'b' = 0x42; 'c' = 0x43; 'd' = 0x44; 'e' = 0x45; 'f' = 0x46; 'g' = 0x47
    'h' = 0x48; 'i' = 0x49; 'j' = 0x4A; 'k' = 0x4B; 'l' = 0x4C; 'm' = 0x4D; 'n' = 0x4E
    'o' = 0x4F; 'p' = 0x50; 'q' = 0x51; 'r' = 0x52; 's' = 0x53; 't' = 0x54; 'u' = 0x55
    'v' = 0x56; 'w' = 0x57; 'x' = 0x58; 'y' = 0x59; 'z' = 0x5A
    '0' = 0x30; '1' = 0x31; '2' = 0x32; '3' = 0x33; '4' = 0x34
    '5' = 0x35; '6' = 0x36; '7' = 0x37; '8' = 0x38; '9' = 0x39
    ';' = 0xBA; '=' = 0xBB; ',' = 0xBC; '-' = 0xBD; '.' = 0xBE; '/' = 0xBF; '`' = 0xC0
    '[' = 0xDB; '\' = 0xDC; ']' = 0xDD; "'" = 0xDE; 'plus' = 0x6B; 'minus' = 0x6D; 'add' = 0x6B; 'subtract' = 0x6D
}

function Get-WindowRectOf {
    param([Parameter(Mandatory)][IntPtr]$Handle)
    $r = New-Object GuiNative+RECT
    if (-not [GuiNative]::GetWindowRect($Handle, [ref]$r)) { return $null }
    [pscustomobject]@{ X = $r.Left; Y = $r.Top; Width = $r.Right - $r.Left; Height = $r.Bottom - $r.Top }
}

function Get-WindowAtPoint {
    param([Parameter(Mandatory)][int]$X, [Parameter(Mandatory)][int]$Y)
    $pt = New-Object GuiNative+POINT
    $pt.X = $X; $pt.Y = $Y
    $h = [GuiNative]::WindowFromPoint($pt)
    if ($h -eq [IntPtr]::Zero) { return $null }
    $root = [GuiNative]::GetAncestor($h, 2)   # GA_ROOT
    $procId = [uint32]0
    [void][GuiNative]::GetWindowThreadProcessId($root, [ref]$procId)
    [pscustomobject]@{
        Handle = $h
        Root   = $root
        Class  = [GuiNative]::ClassName($h)
        Title  = [GuiNative]::Title($h)
        Pid    = [int]$procId
    }
}

function Get-TaskbarRects {
    foreach ($h in [GuiNative]::Windows()) {
        $c = [GuiNative]::ClassName($h)
        if ($c -eq 'Shell_TrayWnd' -or $c -eq 'Shell_SecondaryTrayWnd') {
            $r = Get-WindowRectOf -Handle $h
            if ($r) { $r | Add-Member -NotePropertyName Class -NotePropertyValue $c -PassThru }
        }
    }
}

# Fails before any click that would land on the taskbar or a foreign window.
function Assert-ClickAllowed {
    param(
        [Parameter(Mandatory)][int]$X,
        [Parameter(Mandatory)][int]$Y,
        [int]$ExpectPid = 0,
        [string]$ExpectClass = ''
    )
    foreach ($bar in Get-TaskbarRects) {
        if ($X -ge $bar.X -and $X -lt ($bar.X + $bar.Width) -and $Y -ge $bar.Y -and $Y -lt ($bar.Y + $bar.Height)) {
            throw "Click ($X,$Y) would land on the taskbar ($($bar.Class): $($bar.X),$($bar.Y) $($bar.Width)x$($bar.Height)); pick a point inside the application window."
        }
    }
    $target = Get-WindowAtPoint -X $X -Y $Y
    if (-not $target) { throw "Click ($X,$Y) is outside every window" }
    if ($ExpectPid -gt 0 -and $target.Pid -ne $ExpectPid) {
        throw "Click ($X,$Y) would hit a foreign window: pid=$($target.Pid) class='$($target.Class)' title='$($target.Title)', expected pid=$ExpectPid"
    }
    if ($ExpectClass -and $target.Class -notlike "*$ExpectClass*") {
        throw "Click ($X,$Y) would hit class '$($target.Class)' but '$ExpectClass' was expected"
    }
    $target
}

function Close-WindowsSearch {
    $closed = 0
    foreach ($w in Get-GuiWindows) {
        if (-not $w.Pid) { continue }
        $p = Get-Process -Id $w.Pid -ErrorAction SilentlyContinue
        if ($p -and $p.ProcessName -match '^Search') {
            Close-GuiWindow -Handle $w.Handle
            $closed++
        }
    }
    $closed
}

function Get-CursorPosition {
    $p = New-Object GuiNative+POINT
    [void][GuiNative]::GetCursorPos([ref]$p)
    [pscustomobject]@{ X = $p.X; Y = $p.Y }
}

function Move-Cursor {
    param(
        [Parameter(Mandatory)][int]$X,
        [Parameter(Mandatory)][int]$Y,
        [int]$Steps = 0,
        [int]$StepDelayMs = 0,
        [switch]$Instant,
        [int]$DurationMs = 0,
        [double]$Curve = 0.15,
        [switch]$Trace
    )
    if ($Instant) { [void][GuiNative]::MoveTo($X, $Y); return }
    if ($Steps -gt 1) {
        # Legacy: linear interpolation with fixed step delay.
        $from = Get-CursorPosition
        $visited = @()
        for ($i = 1; $i -le $Steps; $i++) {
            $tt = $i / $Steps
            # NB: variable names must not collide with $X/$Y - PowerShell is case-insensitive
            $posX = [int]($from.X + ($X - $from.X) * $tt)
            $posY = [int]($from.Y + ($Y - $from.Y) * $tt)
            [void][GuiNative]::MoveTo($posX, $posY)
            $visited += [pscustomobject]@{ X = $posX; Y = $posY }
            if ($StepDelayMs -gt 0) { Start-Sleep -Milliseconds $StepDelayMs }
        }
        if ($Trace) { return $visited }
        return
    }
    $pts = Invoke-MousePath -ToX $X -ToY $Y -DurationMs $DurationMs -Curve $Curve -Trace:$Trace
    if ($Trace) { return $pts }
}

# Human-like motion: cubic Bezier path with random bow, minimum-jerk speed
# profile (accelerate, cruise, decelerate), sub-pixel jitter and 1 ms timer.
function Invoke-MousePath {
    param(
        [Parameter(Mandatory)][int]$ToX,
        [Parameter(Mandatory)][int]$ToY,
        [int]$DurationMs = 0,
        [double]$Curve = 0.15,
        [double]$Jitter = 1.2,
        [switch]$Trace
    )
    $from = Get-CursorPosition
    $FromX = $from.X; $FromY = $from.Y
    $dx = $ToX - $FromX
    $dy = $ToY - $FromY
    $dist = [math]::Sqrt([double]$dx * $dx + [double]$dy * $dy)
    if ($dist -lt 2) { [void][GuiNative]::MoveTo($ToX, $ToY); if ($Trace) { return @() }; return }

    if ($DurationMs -le 0) {
        # Roughly Fitts' law: short moves stay snappy, long ones take longer.
        $DurationMs = [int]([math]::Min(1100, [math]::Max(220, 170 + $dist / 2.6)))
    }
    $steps = [int]([math]::Max(10, [math]::Min(200, $DurationMs / 7)))
    $sleepMs = [math]::Max(1, [int]($DurationMs / $steps))

    $rng = New-Object System.Random
    $perpX = 0.0; $perpY = 0.0
    $perpX = -$dy / $dist
    $perpY = $dx / $dist
    $c1 = ($rng.NextDouble() * 2 - 1) * $Curve * $dist
    $c2 = ($rng.NextDouble() * 2 - 1) * $Curve * $dist
    $p1x = $FromX + $dx * 0.33 + $perpX * $c1
    $p1y = $FromY + $dy * 0.33 + $perpY * $c1
    $p2x = $FromX + $dx * 0.66 + $perpX * $c2
    $p2y = $FromY + $dy * 0.66 + $perpY * $c2

    $vx = [GuiNative]::GetSystemMetrics(76); $vy = [GuiNative]::GetSystemMetrics(77)
    $vw = [GuiNative]::GetSystemMetrics(78); $vh = [GuiNative]::GetSystemMetrics(79)

    $visited = @()
    [void][GuiNative]::timeBeginPeriod(1)
    try {
        for ($i = 1; $i -le $steps; $i++) {
            $u = $i / $steps
            # minimum-jerk time warping: starts and ends at zero velocity
            $t = $u * $u * $u * (10 - 15 * $u + 6 * $u * $u)
            $omt = 1 - $t
            $bx = $omt * $omt * $omt * $FromX + 3 * $omt * $omt * $t * $p1x + 3 * $omt * $t * $t * $p2x + $t * $t * $t * $ToX
            $by = $omt * $omt * $omt * $FromY + 3 * $omt * $omt * $t * $p1y + 3 * $omt * $t * $t * $p2y + $t * $t * $t * $ToY
            if ($i -lt $steps) {
                $bx += ($rng.NextDouble() * 2 - 1) * $Jitter
                $by += ($rng.NextDouble() * 2 - 1) * $Jitter
            }
            $bx = [math]::Max($vx + 1, [math]::Min($vx + $vw - 2, [int]$bx))
            $by = [math]::Max($vy + 1, [math]::Min($vy + $vh - 2, [int]$by))
            [void][GuiNative]::MoveTo([int]$bx, [int]$by)
            if ($Trace) { $visited += [pscustomobject]@{ X = [int]$bx; Y = [int]$by } }
            if ($i -lt $steps) { [System.Threading.Thread]::Sleep($sleepMs) }
        }
        [void][GuiNative]::MoveTo($ToX, $ToY)
    } finally {
        [void][GuiNative]::timeEndPeriod(1)
    }
    if ($Trace) { return $visited }
}

function Invoke-MouseDown {
    param([ValidateSet('Left', 'Right', 'Middle')][string]$Button = 'Left')
    $flag = switch ($Button) { 'Left' { 0x0002 } 'Right' { 0x0008 } 'Middle' { 0x0020 } }
    [void][GuiNative]::Button([uint32]$flag)
}

function Invoke-MouseUp {
    param([ValidateSet('Left', 'Right', 'Middle')][string]$Button = 'Left')
    $flag = switch ($Button) { 'Left' { 0x0004 } 'Right' { 0x0010 } 'Middle' { 0x0040 } }
    [void][GuiNative]::Button([uint32]$flag)
}

function Invoke-Click {
    param(
        [int]$X = [int]::MinValue,
        [int]$Y = [int]::MinValue,
        [ValidateSet('Left', 'Right', 'Middle')][string]$Button = 'Left',
        [int]$Count = 1,
        [int]$DelayMs = 40,
        [int]$ExpectPid = 0,
        [string]$ExpectClass = '',
        [switch]$NoGuard
    )
    if ($X -ne [int]::MinValue -and $Y -ne [int]::MinValue) {
        if (-not $NoGuard) { [void](Assert-ClickAllowed -X $X -Y $Y -ExpectPid $ExpectPid -ExpectClass $ExpectClass) }
        Move-Cursor -X $X -Y $Y
        # a human pauses briefly between reaching the target and pressing a button
        Start-Sleep -Milliseconds ([int](60 + (New-Object System.Random).NextDouble() * 70))
    }
    for ($i = 0; $i -lt $Count; $i++) {
        Invoke-MouseDown -Button $Button
        Start-Sleep -Milliseconds $DelayMs
        Invoke-MouseUp -Button $Button
        if ($i -lt $Count - 1) { Start-Sleep -Milliseconds 90 }
    }
}

function Invoke-Drag {
    param(
        [Parameter(Mandatory)][int]$FromX, [Parameter(Mandatory)][int]$FromY,
        [Parameter(Mandatory)][int]$ToX, [Parameter(Mandatory)][int]$ToY,
        [int]$DurationMs = 400,
        [ValidateSet('Left', 'Right', 'Middle')][string]$Button = 'Left'
    )
    Move-Cursor -X $FromX -Y $FromY
    Start-Sleep -Milliseconds 120
    Invoke-MouseDown -Button $Button
    Start-Sleep -Milliseconds 70
    # dragging follows an almost straight, slower path
    Invoke-MousePath -ToX $ToX -ToY $ToY -DurationMs ([math]::Max(450, $DurationMs)) -Curve 0.06 -Jitter 0.8
    Start-Sleep -Milliseconds 90
    Invoke-MouseUp -Button $Button
}

function Invoke-Scroll {
    param([Parameter(Mandatory)][int]$Delta, [int]$X = [int]::MinValue, [int]$Y = [int]::MinValue)
    if ($X -ne [int]::MinValue -and $Y -ne [int]::MinValue) { Move-Cursor -X $X -Y $Y }
    [void][GuiNative]::Wheel($Delta)
}

function Send-Text {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Text, [int]$DelayMs = 0)
    foreach ($ch in $Text.ToCharArray()) {
        [void][GuiNative]::Char($ch)
        [void][GuiNative]::CharUp($ch)
        if ($DelayMs -gt 0) { Start-Sleep -Milliseconds $DelayMs }
    }
}

function Send-Key {
    param([Parameter(Mandatory)][string]$Key)
    $parts = @($Key.ToLower() -split '\+')
    $mods = @()
    $main = $null
    foreach ($p in $parts) {
        if ($script:VkMap.ContainsKey($p) -and $p -in @('ctrl', 'control', 'shift', 'alt', 'win')) {
            $mods += $script:VkMap[$p]
        } else { $main = $p }
    }
    if (-not $main) { throw "Send-Key: no key in '$Key'" }
    if (-not $script:VkMap.ContainsKey($main)) { throw "Send-Key: unknown key '$main'" }
    $vk = [uint16]$script:VkMap[$main]
    foreach ($m in $mods) { [void][GuiNative]::Key([uint16]$m, 0) }
    [void][GuiNative]::Key($vk, 0)
    Start-Sleep -Milliseconds 30
    [void][GuiNative]::Key($vk, 0x0002)
    for ($i = $mods.Count - 1; $i -ge 0; $i--) { [void][GuiNative]::Key([uint16]$mods[$i], 0x0002) }
}

function Get-GuiWindows {
    param([string]$TitleLike)
    $result = @()
    foreach ($h in [GuiNative]::Windows()) {
        $rect = New-Object GuiNative+RECT
        if (-not [GuiNative]::GetWindowRect($h, [ref]$rect)) { continue }
        $procId = [uint32]0
        [void][GuiNative]::GetWindowThreadProcessId($h, [ref]$procId)
        $item = [pscustomobject]@{
            Handle = $h
            Title  = [GuiNative]::Title($h)
            Class  = [GuiNative]::ClassName($h)
            Pid    = $procId
            X      = $rect.Left
            Y      = $rect.Top
            Width  = $rect.Right - $rect.Left
            Height = $rect.Bottom - $rect.Top
            Iconic = [GuiNative]::IsIconic($h)
        }
        if ($TitleLike -and $item.Title -notlike "*$TitleLike*") { continue }
        $result += $item
    }
    $result
}

function Set-GuiForeground {
    param([Parameter(Mandatory)][IntPtr]$Handle)
    # Restore only minimized windows: SW_RESTORE would un-maximize a maximized window.
    if ([GuiNative]::IsIconic($Handle)) { [void][GuiNative]::ShowWindow($Handle, 9) }
    Start-Sleep -Milliseconds 120
    [void][GuiNative]::SetForegroundWindow($Handle)
    Start-Sleep -Milliseconds 120
}

function Close-GuiWindow {
    param([Parameter(Mandatory)][IntPtr]$Handle)
    [void][GuiNative]::PostMessage($Handle, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)   # WM_CLOSE
}

function Get-GuiForegroundWindow {
    $h = [GuiNative]::GetForegroundWindow()
    [pscustomobject]@{ Handle = $h; Title = [GuiNative]::Title($h); Class = [GuiNative]::ClassName($h) }
}
