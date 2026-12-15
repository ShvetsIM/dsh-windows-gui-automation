# Правила работы агента на этом ПК

Выведены из реальных сбоев в этой сессии. Каждый пункт — следствие конкретной
ошибки, а не общая рекомендация.

## Общие принципы

1. **Сначала прочитать состояние, потом действовать.** Перед действием — свежий
   снимок/список окон/файлов; после действия — проверка результата.
2. **Никаких прошлых координат и прошлых снимков.** Состояние экрана, окон и
   списков меняется между вызовами.
3. **Не заявлять об успехе без проверки.** Успех подтверждается файлом, окном,
   заголовком или снимком, а не отсутствием ошибки.
4. **Сомнение — сообщать.** Если не уверен, что видел актуальный кадр, — сказать.

## Координаты и клики

5. **Координаты — только из фреймбуфера** (`Save-Screen`, кроп 1:1).
   Запрещено: брать координаты из превью снимка (масштаб ~1.09 раза);
   брать координаты из `PrintWindow` (устаревший кадр и другая вёрстка — на TIA
   расхождение строк достигало 30 px). Точку брать из **кропа самого элемента**,
   а не из обзорного кадра: глазомер по всему экрану даёт промах до 40–50 px.
6. **Перед каждым кликом — проверка точки**: `Assert-ClickAllowed -ExpectPid`
   и, если известен тип контрола, `-ExpectClass` (`desktop_control`: `expectPid`,
   `expectClass`). Точка на панели задач или в чужом окне → клик не выполнять.
   Проверки процесса недостаточно: клик может попасть в соседний контрол того же
   приложения.
7. **Панель задач — нижние 40 px каждого монитора** (`y ≥ 1040` при 1080p).
   Клик там только осознанно (`-NoGuard`) и только по нужной кнопке: слева от неё
   кнопка «Поиск», попадание в неё открывает поиск и перехватывает фокус.
8. **Кнопку панели задач искать только через MSAA** (`Get-TaskbarButton`,
   `desktop_control action=taskbar`), а не по подписи: UI Automation кнопки панели
   не отдаёт, а оценка положения по тексту подписи промахивается. Клик по кнопке
   **активного** приложения сворачивает его — сверяйте `GetForegroundWindow` или
   передавайте `-Toggle`/`toggle: true` осознанно. После открытия/закрытия окон
   список кнопок перечитывать заново.
9. **Не вызывать `SW_RESTORE` для фокуса** — он снимает максимизацию. Восстанавливать
   только свёрнутые окна (`IsIconic`); максимизацию задавать явно.
10. **Проверять DPI и границы мониторов**, если координаты «плывут»: на этом ПК
    96 DPI, виртуальный стол 3840×1080, два монитора по 1920×1080.

## Окна

11. **Закрывать только то, что открыл сам.** Пользовательские приложения закрывать
    лишь по прямой просьбе.
12. **Порядок закрытия:** видимые окна → крестик; свёрнутые → восстановить и
    крестик; недоступные → «Представление задач» или кнопка на панели задач.
13. **Не трогать системные окна:** `Progman`, `Shell_TrayWnd`,
    `Shell_SecondaryTrayWnd`, окна ввода (IME).
14. **Окно DeepSeek Harness не закрывать** и не сворачивать без необходимости —
    это интерфейс управления.
15. **Проверять всплывающие диалоги**: модальное окно перехватывает фокус, и все
    следующие клики уходят «в никуда». Перечислять окна процесса после каждого шага.

## Ввод

16. **Мышь по умолчанию — человекоподобно** (кривая + minimum-jerk + дрожание).
    `-Instant` только для служебных перестановок.
17. **Возвращать курсор в исходную позицию** после серии действий.
18. **Текст:** короткий — набором с клавиатуры; длинный — через буфер и `Ctrl+V`.
19. **Если сказано «только мышью»** — не использовать клавиатуру и прямые
    Win32-команды для самих действий; диагностика (чтение состояния) допустима.

## Разрушительные действия

20. **Удаление файлов, закрытие приложений, перезапись — только после
    подтверждения.** Подтверждения обязательны всегда, в том числе для своих
    тестовых артефактов. По умолчанию — в корзину, не безвозвратно.
21. **Удалять только свои артефакты** (тестовые проекты, временные файлы), не
    пользовательские данные.
22. **Не запрашивать `sandbox_permissions`, если подтверждения отключены** —
    запрос будет отклонён.

## Приложения с собственной отрисовкой

23. **TIA Portal и подобные:** только фреймбуфер; клики по меню проверять
    снимком; списки — по кнопкам `Remove`/`Browse`, контекстных меню может не быть.
24. **Ждать по состоянию, а не по таймеру.** В тяжёлом инженерном ПО (TIA Portal)
    после подтверждения (OK/Create) дождаться **ожидаемого состояния**: нужный узел
    появился в дереве (например, `PLC_1 [CPU 1211C DC/DC/DC]`), устройство
    исчезло после удаления, сменился заголовок. Фиксированная пауза проверкой не
    является: TIA может отрисовать результат заметно позже. Счётчик файлов
    проекта **не заменяет** проверку дерева: при добавлении и удалении устройства
    он может не измениться. Дополнительный признак занятости TIA — **синий кружок
    над курсором**: пока он виден, команда ещё выполняется; дождаться исчезновения.
    Таймаут обязателен.
25. **Помнить, что `Remove` в TIA чистит только список**, файлы остаются на диске —
    это написано в самом диалоге.
26. **Окна TIA Portal изменять только мышью и клавиатурой.** API-действия с окнами
    TIA (`SetWindowPos`, `ShowWindow`, `SetForegroundWindow`, `PostMessage`/`WM_CLOSE`,
    закрытие процесса и т.п.) допустимы **только если действие невозможно выполнить
    мышью или клавиатурой**. Тогда в отчёте указать: что именно не получилось
    мышью, почему и какой API-вызов применён.
    Предпочтительные «человеческие» способы: развернуть — двойной клик по заголовку
    или клик по кнопке «Развернуть»; переместить — перетаскивание за заголовок;
    закрыть — крестик; свернуть — кнопка «Свернуть». Чтение состояния (перечисление
    окон, снимки, `GetWindowRect`) — не действие, оно разрешено всегда.

## Гигиена и отчётность

27. Скриншоты-доказательства — в `gui/evidence/`, временные файлы — в `gui/.tmp/`
    и удаляются после задачи.
28. Не оставлять за собой мусор: лишние окна, копии файлов, курсор в неудобном месте.
29. **Отчёт:** что сделано, чем проверено, что осталось/ограничения — кратко.
30. **Перед большой задачей (десятки шагов GUI) проверить остаток контекста:**
    `desktop_control action=context` (`gui/context.ps1`). В отчёте есть
    `contextWindow`, `used`, `free`, `pressure`; объём планировать по `free` и
    `pressureFree`. Длина переписки — не мера остатка бюджета; это оценка, а не
    факт, и её нельзя называть точным числом.

## Инструменты (gui/)

- `Save-Screen` / `Save-WindowScreen` — живые пиксели и координаты 1:1.
- `Save-WindowCapture` — только для просмотра содержимого окна, не для координат.
- `Assert-ClickAllowed`, `Get-WindowAtPoint`, `Get-TaskbarRects` — проверка кликов.
- `Move-Cursor` (плавно), `Invoke-Click -ExpectPid`, `Invoke-Drag`, `Send-Text`.
- `Find-GuiImage`, `Find-CursorOnScreenshot`, `Save-ScreenCursor` — распознавание.
- `Get-DesktopIcon`, `Set-DesktopIconPosition` — значки рабочего стола.

---

# Desktop automation rules for this PC

Derived from real failures in this session. Every item follows a concrete mistake,
not a general recommendation.

## General principles

1. **Read the state first, then act.** A fresh screenshot, window list, or file
   check before the action; verification of the result after it.
2. **No stale coordinates and no stale screenshots.** Screen, window, and list state
   changes between calls.
3. **Do not claim success without verification.** Success is proven by a file, a
   window, a title, or a screenshot, not by the absence of an error.
4. **Report doubt.** If unsure the frame was current, say so.

## Coordinates and clicks

5. **Coordinates come only from the framebuffer** (`Save-Screen`, 1:1 crop).
   Forbidden: taking coordinates from a screenshot preview (roughly 1.09x scale);
   taking coordinates from `PrintWindow` (stale frame and different layout — on TIA
   rows diverged by up to 30 px). Take the point from a **crop of the control
   itself**, not from an overview frame: eyeballing the whole screen is off by up
   to 40-50 px.
6. **Validate the point before every click:** `Assert-ClickAllowed -ExpectPid` and,
   when the control type is known, `-ExpectClass` (`desktop_control`: `expectPid`,
   `expectClass`). A taskbar point or a foreign window → do not click. A process
   check alone is not enough: the click can land on a neighbouring control of the
   same application.
7. **The taskbar occupies the bottom 40 px of each monitor** (`y ≥ 1040` at 1080p).
   Click there only deliberately (`-NoGuard`) and only on the intended button: the
   Search button sits to its left, and hitting it opens Search and steals focus.
8. **Find a taskbar button through MSAA only** (`Get-TaskbarButton`,
   `desktop_control action=taskbar`), never by guessing from the label: UI
   Automation does not expose taskbar buttons, and estimating from label text
   misses the target. Clicking the button of the **already-active** application
   minimizes it — check `GetForegroundWindow` or pass `-Toggle`/`toggle: true`
   deliberately. Re-read the button list after any window opens or closes.
9. **Do not call `SW_RESTORE` just to focus** — it removes maximization. Restore
   only minimized windows (`IsIconic`); maximize explicitly.
10. **Check DPI and monitor bounds when coordinates drift:** on this PC 96 DPI, a
    3840×1080 virtual desktop, two 1920×1080 monitors.

## Windows

11. **Close only what you opened yourself.** Close user applications only on an
    explicit request.
12. **Closing order:** visible windows → close button; minimized → restore, then
    close; unreachable → Task View or the taskbar button.
13. **Do not touch system windows:** `Progman`, `Shell_TrayWnd`,
    `Shell_SecondaryTrayWnd`, input windows (IME).
14. **Do not close or minimize the DeepSeek Harness window** without need — it is
    the control interface.
15. **Watch for popups:** a modal window takes focus and every following click goes
    nowhere. Enumerate the process windows after each step.

## Input

16. **Mouse by default moves like a human** (Bezier + minimum-jerk + jitter).
    `-Instant` only for service moves.
17. **Return the cursor to its original position** after a series of actions.
18. **Text:** short by typing; long through the clipboard and `Ctrl+V`.
19. **When "mouse only" is required**, do not use the keyboard or direct Win32
    commands for the actions themselves; diagnostics (reading state) are allowed.

## Destructive actions

20. **Deleting files, closing applications, overwriting — only after
    confirmation.** Confirmations are mandatory always, including for your own test
    artifacts. Recycle Bin by default, not permanent deletion.
21. **Delete only your own artifacts** (test projects, temporary files), not user
    data.
22. **Do not request `sandbox_permissions` when approvals are disabled** — the
    request will be rejected.

## Applications with custom rendering

23. **TIA Portal and similar:** framebuffer only; verify menu clicks with a
    screenshot; lists through the `Remove`/`Browse` buttons, context menus may not
    exist.
24. **Wait for a state, not for a timer.** In heavy engineering software (TIA
    Portal), after confirming (OK/Create) wait for the **expected state**: the
    required tree node appeared (for example `PLC_1 [CPU 1211C DC/DC/DC]`), the
    device disappeared after deletion, the title changed. A fixed pause is not a
    check: TIA may render the result noticeably later. The project file count is
    **not a substitute** for checking the tree: adding or deleting a device may
    leave it unchanged. An additional TIA busy signal is the **blue circle above
    the cursor**: while it is visible the command is still running, so wait until
    it disappears. A timeout is mandatory.
25. **Remember that `Remove` in TIA clears only the list**; files stay on disk — the
    dialog itself says so.
26. **Change TIA Portal windows only with mouse and keyboard.** API actions on TIA
    windows (`SetWindowPos`, `ShowWindow`, `SetForegroundWindow`,
    `PostMessage`/`WM_CLOSE`, killing the process, and so on) are allowed **only if
    the action cannot be done with mouse or keyboard**. Then state in the report what
    failed with the mouse, why, and which API call was used.
    Preferred human ways: maximize — double-click the title bar or click Maximize;
    move — drag the title bar; close — the X button; minimize — the Minimize button.
    Reading state (window enumeration, screenshots, `GetWindowRect`) is not an action
    and is always allowed.

## Hygiene and reporting

27. Evidence screenshots go to `gui/evidence/`, temporary files to `gui/.tmp/`, and
    are cleaned after the task.
28. Leave no litter: extra windows, file copies, the cursor in an awkward place.
29. **Report:** what was done, what verified it, what remains / limitations —
    briefly.
30. **Before a large task (dozens of GUI steps) check the remaining context:**
    `desktop_control action=context` (`gui/context.ps1`). The report has
    `contextWindow`, `used`, `free`, `pressure`; plan the scope from `free` and
    `pressureFree`. The length of the conversation is not a measure of the
    remaining budget: it is an estimate, not a fact, and it must not be presented
    as an exact number.

## Tools (gui/)

- `Save-Screen` / `Save-WindowScreen` — live pixels and 1:1 coordinates.
- `Save-WindowCapture` — only to view window content, not for coordinates.
- `Assert-ClickAllowed`, `Get-WindowAtPoint`, `Get-TaskbarRects` — click validation.
- `Move-Cursor` (smooth), `Invoke-Click -ExpectPid`, `Invoke-Drag`, `Send-Text`.
- `Find-GuiImage`, `Find-CursorOnScreenshot`, `Save-ScreenCursor` — recognition.
- `Get-DesktopIcon`, `Set-DesktopIconPosition` — desktop icons.
