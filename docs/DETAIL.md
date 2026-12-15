# Desktop automation

Adds one tool, `desktop_control`, that carries the GUI automation stack built and
verified on this PC.

## Tool actions

| Action | What it does |
|---|---|
| `screenshot` | Saves a PNG of the virtual desktop (or a region) and returns its path, origin, and size. Read it with `read_image`. |
| `click` | Human-like move to `x, y`, then a click. Validates the point first: a taskbar point or a window of another process is refused. Use `expectPid` to pin the target. |
| `move` | Human-like cursor move (Bezier path, minimum-jerk speed, jitter); `instant` teleports for service moves. |
| `type` | Types text through Unicode `SendInput`, so Cyrillic and other layouts work. |
| `key` | Sends a key or hotkey such as `enter`, `ctrl+s`, `alt+f4`. |
| `windows` | Lists visible windows with pid, class, title, rectangle, iconic and DWM-cloaked state. |
| `find_image` | Template match over a fresh screenshot; returns match centres and scores. |
| `find_cursor` | Finds the cursor in a screenshot: by shape first, by the magenta marker as a fallback. |
| `icons` | Lists desktop icon names and positions read from the shell list view. |
| `taskbar` | Lists taskbar buttons with exact rectangles from MSAA (UI Automation does not expose them). |
| `taskbar_click` | Clicks the centre of the taskbar button whose accessible name matches; skips deliberately when that application is already active, `toggle: true` forces the click that minimizes it. |
| `rules` | Returns the desktop automation rules text. |
| `context` | Reports the session context usage and remaining budget (window, used, free, pressure, breakdown) from the DSH session projection cache. |

## Rules

The rules live in `RULES.md` inside this package and are read on demand by
`action=rules`. They are deliberately **not** registered as a global skill and not
written to a workspace instruction file: they apply only to a session that uses this
plugin and asks for them. Edit `RULES.md` to change them; the file is read on every
call, so no reload is needed.

## Requirements

- Windows with Windows PowerShell 5.1 (`powershell.exe`).
- Two-monitor geometry is read at runtime; nothing is hardcoded.
- `find_image` and `find_cursor` need Python with Pillow and numpy. The plugin
  looks for `DSH_PYTHON`, then the DSH runtime Python, then `python` on `PATH`.
  Set `pythonPath` in the plugin config to pin an interpreter.
- The host process must be able to inject input: a low-integrity sandbox token
  blocks `SendInput` and `SetCursorPos` with UIPI, and the tools then report the
  failure instead of silently doing nothing.

## Safety

`click` refuses to act when the target point belongs to the taskbar or to a
process other than `expectPid`; the refusal is returned as the tool error. The
tool never closes windows, deletes files, or changes the profile on its own.

## Screenshots and paths

Captures default to `%TEMP%\dsh-gui\`. Pass `path` to store them elsewhere, for
example inside the workspace when a file should survive the session.
