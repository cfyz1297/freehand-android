# dsh-go: полный разбор для Freehand Android

Источник: `ccch1mneyyy/dsh-go` (Android/Flutter, AGPL-3.0), каталог `app/lib`,
`docs/guide/en/*`, `app/test/*`. Разбор сделан по экранам, состояниям и тестам,
а не по названиям файлов. Цель — не копировать DSH-протокол, а повторить
пользовательские возможности и качество взаимодействия в самодостаточном Freehand.

## 1. Архитектура dsh-go

```
app/lib/ui/**        экраны и компоненты
app/lib/state/**     Riverpod-состояние (каталог моделей, настройки, права, голос)
app/lib/remote/**    SSH и DSH Remote
packages/dsh_client  протокол к DSH-хосту
runtime/bridge/**    нативные мосты (phone control, файлы, voice)
app/test/**          unit/widget/golden-тесты для каждого модуля
```

Ключевые отличия от Freehand:

- dsh-go — клиент к DSH-хосту; Freehand — сам PRoot+Ubuntu+FreeHand.
- dsh-go общается через `session/modelCatalog` и host events; Freehand — через
  REST `/api/*`, SSE и workbench-ручки.
- dsh-go имеет собственную экосистему (плагины, pets, tavern, forum, bots);
  Freehand использует skills/MCP и не должен копировать эти подсистемы буквально.

## 2. Карта экранов и функций

### Shell и навигация (`ui/shell`, `ui/session`, `ui/workspace`)

- Боковой drawer: список чатов, поиск, новые чаты, проекты/папки, pinned/archive,
  фильтры All/Running/Pending/Unread, сортировка, управление папками.
- Нижняя навигация: чаты, all features, настройки; долгое нажатие настройки — поиск.
- Широкий экран: постоянный drawer, центрированный контент, правая панель shortcuts.
- Новый чат создаётся только после первого сообщения; пустые чаты не появляются.
- Свайп слева открывает drawer; свайп справа — shortcuts (плагины, engine, settings).
- Переключение хоста/проекта сохраняет черновик и выбранную модель.

Freehand: drawer/поиск/проекты/branch/worktree есть частично; нет папок,
фильтров, shortcuts, batch-операций и строгого «чат только после первого сообщения».

### Chat (`ui/chat`, 133 файла)

- Composer: модель, effort, вложения (фото/камера/файл, до 9), voice, `+`-панель,
  permissions/plan mode, create image/video, send modes.
- Send modes: steer (виден на следующем шаге), interrupt and send, queue.
  Долгое нажатие Send; у очереди Send now / Steer instead / Undo.
- Streaming: thinking/tool steps, fold процесса после turn, финальный ответ,
  copy/quote/select text, regenerate, edit & resend, версии ответа, branch here.
- Questions/approvals: карточки, allow once/chat, auto-approval capsule, receipts.
- Markdown: code, tables, math, links, images, task lists, stream-safe highlight.
- Tool cards: свёрнутые/развёрнутые, diff, изображения, ошибки, длинный output.
- Artifacts: PDF/office/image preview, save/share, file changes.
- Search/quote/mentions: `@` файлы и чаты, `/` команды, hardware keyboard.
- Empty/error/loading states, scroll anchoring, live clock, haptic/motion.
- Model catalog: channels, cards, search, favorites/recent, effort, read-only/stale.

Freehand: базовый streaming, markdown, tool blocks, queue, images, `/`/`@`,
git panel; нет send modes (добавлены в 0.3.6), regenerate/версий, approvals UI,
plan mode, artifacts preview в чате, папок, shortcuts, hardware keyboard.

### Models и providers (`ui/providers`, `ui/chat/model_sheet.dart`, state)

- Групповой каталог по каналам; переключение канала не меняет модель.
- Tap модели применяет сразу; effort pills; favorites/recent; управление моделями.
- Новые чаты: last choice / fixed default, подтверждение сохранения у хоста.
- Провайдеры: official/subscriptions/custom; OpenAI/Anthropic/Responses;
  Fetch models, Add manually, context/max output/input/thinking, Test connection,
  edit/delete, key replace/keep/clear.
- Read-only и stale-состояния; ошибка ключа не прячет остальные каналы.
- DeepSeek account/balance; ChatGPT/Claude subscriptions.

Freehand: групповая модель (0.3.4/0.3.5), custom key, OpenCode Go; нет метаданных,
теста ключа, fixed defaults, DeepSeek account; форма провайдера упрощена.

### Settings (`ui/settings`, `ui/engine_settings`, `ui/access`)

- Группы: AI, Capabilities, Appearance, General, Hosts, Help/About.
- Поиск настроек с переходами к подсвеченной строке; top account/engine card.
- AI: models, permissions, personalization, visual replies, agent presets.
- Capabilities: phone control, web search, plugins, images/video.
- Appearance: theme, chat text size, collapse steps, pets.
- General: interface mode, haptics/sounds, language, notifications, voice,
  performance, background running, system permissions, privacy/sharing.
- Hosts: local engine, remote, engine parameters (subagent, agent loop, command exec).
- About: version, update check/install, licenses, diagnostics, community, help.
- Permissions: current chat/default, read-only/workspace/full, phone files.

Freehand: базовые settings, язык, акцент, уведомления; нет поиска, permissions,
text size, звуков, performance, update checker, all features.

### Onboarding и engine (`ui/onboarding`, `ui/engine`, `ui/launch`, `ui/safe_mode`)

- Выбор local/remote, установка runtime, прогресс, ошибки, retry/reset/uninstall.
- Автостарт, foreground service, battery optimization guidance, background alerts.
- Safe mode при падении, диагностика, логи, экспорт bundle.
- Version/update flow, установка APK через Shizuku/ADB, signature checks.

Freehand: local PRoot install/start, foreground service, log; нет remote wizard,
reset/uninstall, автостартовых подсказок, safe mode, update installer.

### Files/terminal/workbench (`ui/files`, `ui/terminal`, `ui/workspace`)

- Workspace list/add/rename/pin/group/remove; проект и рабочая папка.
- Files: дерево, preview, upload, download, rename/delete.
- Terminal: вкладки, keys, команды в workspace, stdin.
- Git: diff, stage, commit, branches, worktrees, PR status.
- All features: trajectory, changes, files, progress, context, subagents,
  background jobs, terminal, export ZIP.

Freehand: git panel, workbench sheet, files, terminal, workspaces; нет all-features
hub, trajectory/context страницы, background jobs UI, PR.

### Native (`phone`, `notify`, `speech`, `share`, `media`, `clipboard`, `wallpaper`)

- Phone control: screen read/tap/type, floating bar, confirmation modes, app rules,
  non-disruptive mode, Shizuku/ADB.
- Notifications: turn complete, error/stopped, approval, question; permissions.
- Voice: input, TTS, calls, background calls, voice model.
- Share/replay: encrypted links, replay, share cards, QR, export.
- Media: image/video viewers, gallery, generated media, save.
- Clipboard/wallpaper/launch screen/icons.

Freehand: local notifications о завершении, image viewer, share Markdown/HTML;
нет phone control, voice, replay, share links, media generation.

### Advanced (`plugins`, `agents`, `remote`, `schedules`, `tavern`, `pets`, `forum`, `bots`)

- Plugins: install/enable/update/remove, native UI cards/panels, settings.
- Subagents/teams: lineage, three columns, settings.
- Remote: SSH/DSH Remote, host switch, session transfer.
- Schedules: create/edit/run history/authorization.
- Tavern, pets, forum, bots — отдельные продукты/экосистема dsh-go.

Freehand: skills/MCP есть частично; плагинов, subagents, schedules, remote UI,
tavern/pets/forum/bots нет. Копировать их буквально нецелесообразно; нужен
применимый аналог (MCP/skills, remote server, automation через FreeHand).

## 3. Сквозные требования

- **Состояния**: loading, empty, error, offline, read-only, stale, busy, queued,
  stopping, failed — у каждого свой вид и действие.
- **Безопасность**: fail-closed, подтверждение destructive, секреты только в
  приватном хранилище, никаких ключей в логах.
- **Доступность**: semantics, размер текста, hardware keyboard, reduced motion.
- **Локализация**: en/ru, паритет строк, никаких серверных текстов в уведомлениях.
- **Тесты**: widget/golden для экранов, unit для логики, интеграционные для API.
- **Производительность**: ленивые списки, кэш каталога, без rebuild всего чата.

## 4. Батч-план Freehand

**Batch 1 — models/providers**
- каталог по каналам, favorites/recent (есть), метаданные, тест ключа,
  fixed/default, форма провайдера, manage models.
- acceptance: смена канала/модели в новом и старом чате, ошибка ключа, пустой каталог.

**Batch 2 — composer/chat core**
- send modes, очередь send-now/undo, вложения до 9, `/`/`@`, hardware keyboard,
  stop/reconnect, стабильный scroll.
- acceptance: steer/queue/interrupt на живом turn; вложение; команда; клавиатура.

**Batch 3 — messages/render**
- regenerate, edit & resend, версии, цитаты, tool cards, markdown, artifacts.
- acceptance: regenerate последнего ответа, откат версии, diff/PDF preview.

**Batch 4 — settings/appearance**
- permissions, text size, themes, звуки/тактильность, поиск настроек, all features.
- acceptance: сохранение и применение без перезапуска.

**Batch 5 — workbench/native**
- files/terminal/git/workspace, notifications per event, export/diagnostics.
- acceptance: файлы и терминал в проекте, экспорт, уведомления.

**Batch 6 — advanced**
- remote hosts, MCP/skills UI, schedules/subagents, phone control — только
  применимая часть с честными ограничениями.

**Один релиз** — после Batch 1–3 минимум; версия 0.4.0, полный CI и проверка
на телефоне. До этого теги не ставить.
