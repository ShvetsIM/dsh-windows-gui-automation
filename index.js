import { execFile } from 'node:child_process'
import { promisify } from 'node:util'
import { existsSync, mkdirSync, readFileSync } from 'node:fs'
import path from 'node:path'
import os from 'node:os'
import { fileURLToPath } from 'node:url'

const execFileAsync = promisify(execFile)
const here = path.dirname(fileURLToPath(import.meta.url))
const scriptsDir = path.join(here, 'scripts')
const rulesPath = path.join(here, 'RULES.md')

export const name = 'windows-gui-automation'
export const inject = ['tools', 'workingDirectory']

const ACTIONS = [
  'screenshot', 'click', 'move', 'type', 'key',
  'windows', 'find_image', 'find_cursor', 'icons', 'taskbar', 'taskbar_click', 'context', 'rules',
]

function powershellPath() {
  const root = process.env.SystemRoot || 'C:\\Windows'
  const candidate = path.join(root, 'System32', 'WindowsPowerShell', 'v1.0', 'powershell.exe')
  return existsSync(candidate) ? candidate : 'powershell.exe'
}

function defaultCaptureDir() {
  const dir = path.join(os.tmpdir(), 'dsh-gui')
  mkdirSync(dir, { recursive: true })
  return dir
}

function buildScriptArgs(args) {
  const ps = []
  const push = (flag, value) => {
    if (value === undefined || value === null || value === '') return
    if (typeof value === 'boolean') { if (value) ps.push(flag); return }
    ps.push(flag, String(value))
  }
  switch (args.action) {
    case 'screenshot':
      push('-Out', args.path)
      push('-X', args.x); push('-Y', args.y)
      push('-Width', args.width); push('-Height', args.height)
      return ['capture.ps1', ps]
    case 'click':
      push('-X', args.x); push('-Y', args.y)
      push('-Button', args.button); push('-Count', args.count); push('-ExpectPid', args.expectPid)
      push('-Class', args.expectClass)
      return ['click.ps1', ps]
    case 'move':
      push('-X', args.x); push('-Y', args.y)
      push('-Instant', args.instant); push('-DurationMs', args.durationMs)
      return ['move.ps1', ps]
    case 'type':
      push('-Text', args.text)
      return ['type.ps1', ps]
    case 'key':
      push('-Key', args.key)
      return ['key.ps1', ps]
    case 'windows':
      push('-TitleLike', args.titleLike)
      return ['windows.ps1', ps]
    case 'find_image':
      push('-Template', args.template); push('-Threshold', args.threshold)
      push('-Scales', args.scales); push('-Limit', args.limit)
      return ['find-image.ps1', ps]
    case 'find_cursor':
      push('-Screenshot', args.screenshot); push('-Threshold', args.threshold)
      return ['find-cursor.ps1', ps]
    case 'icons':
      return ['icons.ps1', ps]
    case 'taskbar':
      return ['taskbar.ps1', ps]
    case 'taskbar_click':
      push('-Name', args.name)
      push('-Toggle', args.toggle)
      return ['taskbar.ps1', ps]
    case 'context':
      push('-SessionId', args.sessionId)
      return ['context.ps1', ps]
    default:
      return null
  }
}

export async function apply(ctx, config) {
  let defineTool = (definition) => definition
  try {
    const mod = await import('@deepseek-ai/dsh-tools')
    if (typeof mod.defineTool === 'function') defineTool = mod.defineTool
  } catch {
    // The shipped package is normally resolvable; a plain definition is accepted otherwise.
  }

  const pythonPath = typeof config?.pythonPath === 'string' ? config.pythonPath : ''

  const runScript = async (args) => {
    const built = buildScriptArgs(args)
    if (built === null) throw new Error(`unknown action: ${String(args.action)}`)
    const [script, scriptArgs] = built
    const file = path.join(scriptsDir, script)
    const env = { ...process.env }
    if (pythonPath) env.DSH_PYTHON = pythonPath
    let stdout
    try {
      const result = await execFileAsync(powershellPath(), [
        '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', file, ...scriptArgs,
      ], { windowsHide: true, timeout: 180000, maxBuffer: 16 * 1024 * 1024, encoding: 'utf8', env })
      stdout = result.stdout
    } catch (error) {
      const stderr = typeof error?.stderr === 'string' ? error.stderr.trim() : ''
      const message = stderr || error?.message || String(error)
      throw new Error(`desktop_control ${args.action} failed: ${message}`)
    }
    const lines = String(stdout).trim().split(/\r?\n/).filter((line) => line.trim().startsWith('{'))
    const last = lines[lines.length - 1]
    if (!last) return { ok: true, action: args.action, raw: String(stdout).trim() }
    try { return JSON.parse(last) } catch { return { ok: true, action: args.action, raw: String(stdout).trim() } }
  }

  const tool = defineTool({
    name: 'desktop_control',
    description:
      'Control this Windows desktop through the bundled GUI automation stack. '
      + 'Actions: screenshot (save a PNG of the virtual desktop), click (x, y, optional button/count/expectPid), '
      + 'move (x, y, optional instant), type (text), key (hotkey like ctrl+s), windows (list visible windows with pid/rect/cloaked), '
      + 'find_image (template path, threshold), find_cursor (screenshot path), icons (desktop icon names and positions), '
      + 'taskbar (exact taskbar button rectangles from MSAA), taskbar_click (name: click the matching taskbar button centre), '
      + 'context (session context usage and remaining budget from the DSH session cache), '
      + 'rules (the desktop automation rules). Coordinates must come from a fresh screenshot of the framebuffer; '
      + 'click validates the point first and refuses taskbar or foreign-window targets. '
      + 'Call action=rules first to load the desktop automation rules: they ship inside this plugin and are not registered as a global skill.',
    parameters: {
      action: {
        type: 'string',
        required: true,
        enum: ACTIONS,
        description: 'Operation to perform.',
      },
      x: { type: 'number', description: 'Screen X in virtual-desktop pixels (click, move, screenshot region).' },
      y: { type: 'number', description: 'Screen Y in virtual-desktop pixels (click, move, screenshot region).' },
      width: { type: 'number', description: 'Screenshot region width; omit for the whole virtual screen.' },
      height: { type: 'number', description: 'Screenshot region height; omit for the whole virtual screen.' },
      path: { type: 'string', description: 'Output PNG path for screenshot; defaults to the temp directory.' },
      button: { type: 'string', enum: ['Left', 'Right', 'Middle'], description: 'Mouse button for click.' },
      count: { type: 'integer', description: 'Click count; use 2 for a double click.' },
      expectPid: { type: 'integer', description: 'Require the window under (x, y) to belong to this process.' },
      expectClass: { type: 'string', description: 'Require the window class under (x, y) to contain this substring, e.g. BUTTON.' },
      instant: { type: 'boolean', description: 'Move instantly instead of human-like motion.' },
      durationMs: { type: 'integer', description: 'Human-like move duration in milliseconds.' },
      text: { type: 'string', description: 'Text to type with Send-Text.' },
      key: { type: 'string', description: 'Key or hotkey, e.g. enter, ctrl+s, alt+f4.' },
      template: { type: 'string', description: 'Template image path for find_image.' },
      threshold: { type: 'number', description: 'Match threshold 0..1; default 0.8 for find_image, 0.6 for find_cursor.' },
      scales: { type: 'string', description: 'Comma separated scales for find_image, e.g. 0.9,1.0,1.1.' },
      screenshot: { type: 'string', description: 'Screenshot path for find_cursor.' },
      titleLike: { type: 'string', description: 'Filter windows by title substring.' },
      name: { type: 'string', description: 'Accessible name (or its part) of the taskbar button for taskbar_click.' },
      toggle: { type: 'boolean', description: 'For taskbar_click: click even when the application is already active, which minimizes it.' },
      sessionId: { type: 'string', description: 'For context: session id; omit to read the most recently active session.' },
    },
    output: {
      schema: {
        type: 'object',
        additionalProperties: false,
        properties: {
          text: { type: 'string', description: 'Human-readable result of the action.' },
        },
        required: ['text'],
      },
      render: (_args, value) => [{ type: 'text', text: value.text }],
    },
    async execute(args) {
      if (args.action === 'rules') {
        let content = ''
        try { content = readFileSync(rulesPath, 'utf8') } catch { content = 'RULES.md is missing from the plugin package.' }
        return { text: content }
      }
      const result = await runScript(args)
      const payload = JSON.stringify(result)
      return { text: `${args.action}: ${payload}` }
    },
  })

  ctx.tools.register(tool)
}
