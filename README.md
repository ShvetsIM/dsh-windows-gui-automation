# Автоматизация рабочего стола (dsh-windows-gui-automation)

Локальный бандл DeepSeek Harness: инструмент управления рабочим столом и набор
правил, который лежит внутри пакета.

- **Инструмент** `desktop_control`: `screenshot`, `click`, `move`, `type`, `key`,
  `windows`, `find_image`, `find_cursor`, `icons`, `taskbar`, `taskbar_click`,
  `context`, `rules`.
- **Правила** — файл `RULES.md`, отдаётся действием `action=rules`. Это не
  глобальный скилл и не файл инструкций рабочей области, поэтому правила
  действуют только там, где плагин используется.
- **Скрипты** — стек PowerShell и Python из папки `gui/`, скопированный в
  `scripts/`.

## Установка

Из этой папки: **Плагины → Добавить плагин**, либо
`plugin_manager` `install_bundle`, указав абсолютный путь к каталогу как `target`.

## Использование

```text
desktop_control action=rules                 → правила (русский + английский)
desktop_control action=screenshot            → путь к PNG
desktop_control action=windows titleLike="TIA"
desktop_control action=click x=2482 y=186 expectPid=6072
desktop_control action=type text="Привет"
desktop_control action=key key=ctrl+s
```

## Требования

Windows с Windows PowerShell 5.1, Python с Pillow и numpy для `find_image` и
`find_cursor`. Токен процесса не должен быть Low IL, иначе инъекция ввода
блокируется UIPI.

Подробности — в `docs/DETAIL.md`. Правила — в `RULES.md`.

---

# Desktop automation (dsh-windows-gui-automation)

Local DeepSeek Harness bundle: a desktop control tool plus the rule set shipped
inside the package.

- **Tool** `desktop_control`: `screenshot`, `click`, `move`, `type`, `key`,
  `windows`, `find_image`, `find_cursor`, `icons`, `taskbar`, `taskbar_click`,
  `context`, `rules`.
- **Rules** — `RULES.md`, returned by `action=rules`. They are neither a global
  skill nor a workspace instruction file, so they apply only where this plugin is
  used.
- **Scripts** — the PowerShell and Python stack from `gui/`, copied into `scripts/`.

## Installation

From this directory: **Plugins → Add plugin**, or `plugin_manager`
`install_bundle` with this absolute directory as `target`.

## Usage

```text
desktop_control action=rules                 → rules (Russian + English)
desktop_control action=screenshot            → path to a PNG
desktop_control action=windows titleLike="TIA"
desktop_control action=click x=2482 y=186 expectPid=6072
desktop_control action=type text="Hello"
desktop_control action=key key=ctrl+s
```

## Requirements

Windows with Windows PowerShell 5.1, and Python with Pillow and numpy for
`find_image` and `find_cursor`. The process token must not be Low IL, otherwise
input injection is blocked by UIPI.

Details in `docs/DETAIL.md`; rules in `RULES.md`.
