# dsh-go parity map

Источник: `ccch1mneyyy/dsh-go` (изучен commit `99185ce`, `docs/guide/en/*`,
`app/lib/**`, `app/test/**`). Цель — повторить пользовательские возможности и
качество взаимодействия dsh-go в самодостаточном Freehand Android, не ломая
оригинальный протокол и поведение Microsoft Freehand.

Статусы: **есть** — работает; **частично** — базовая версия; **нет** —
отсутствует; **неприменимо** — зависит от DSH-хоста/плагинов или в upstream
Freehand нет соответствующего API.

## Чат

| Возможность dsh-go | Поведение dsh-go | Freehand Android |
|---|---|---|
| Новый чат по первому сообщению | Пустой чат не создаётся | **есть** |
| Модель в composer/заголовке | Открывает Choose model, tap применяет сразу | **есть** (каталог по каналам, поиск, карточки) |
| Каналы провайдеров в селекторе | Пилюли провайдеров, переключение канала не меняет модель | **есть** |
| Избранное/недавние модели | По каждому каналу | **есть** |
| Thinking effort | Пилюли под моделями, tap применяет | **есть** |
| Метаданные модели | Контекст, цена, input, thinking | **частично** (label/description; upstream `/api/models` не отдаёт остальное) |
| Вложения: фото/камера/файл | До 9, превью, лимиты | **частично** (до 9 изображений из галереи, 4 МБ; файлы — через `@`-пути; upstream принимает только изображения) |
| Просмотр изображений | Zoom, swipe, save/share | **частично** (полноэкранный просмотр, без zoom/swipe/save) |
| Голосовой ввод | Система/DeepSeek/модель | **частично** (системный `SpeechRecognizer`, без облачных/модельных движков) |
| Озвучивание ответов | TTS, пропуск кода/таблиц | **частично** (Android TTS всей реплики, без выбора голоса) |
| Голосовой звонок | Диалог, фон, approvals | **нет** |
| Генерация картинок/видео | Плагин, Create-режим | **нет** (зависит от плагинов DSH) |
| Очередь/steer/interrupt | Long-press send, send now/undo | **есть** |
| Вопросы и approvals | Карточки, allow once/chat, receipts | **неприменимо** (в upstream Freehand нет интерактивных approvals; agent выполняет инструменты напрямую) |
| Plan mode, permissions | Капсулы над composer | **нет** (в upstream Freehand нет permission presets; есть trust для папок) |
| `/` команды и `@` файлы | Палитра, навигация клавиатурой | **частично** (палитра команд и файлов; стрелки/Enter по палитре не обрабатываются) |
| Markdown/код/таблицы/математика | Полный рендер, copy | **частично** (`flutter_markdown`, код-блоки, копирование ответа; математика — как текст) |
| Tool cards | Сворачивание, изображения, diff | **частично** (сворачивание, статус, output, copy; изображения/diff — в workbench) |
| Artifacts | Preview PDF/office/image, share/save | **частично** (workbench: файлы, изображения, PDF, HTML; офисные форматы не рендерятся) |
| Diff изменений | Inline/полный, stage | **есть** (git panel/workbench) |
| Цитаты, копирование, выбор текста | Долгое нажатие | **есть** (кнопки Quote/Copy/Edit, SelectableText) |
| Regenerate / edit & resend | Версии ответов | **частично** (regenerate и edit последнего сообщения через rewind; in-place версий нет в upstream) |
| Branch/fork | Отдельный чат | **есть** |
| Переключение версий | Previous/next | **нет** (upstream хранит ветки/rewind, а не версии) |
| Поиск по чатам | Глобальный | **есть** |
| Папки и фильтры | All/Running/Pending/Unread | **частично** (проекты, pinned, архив, trash; папок и unread нет в upstream) |
| Pin/archive/delete batch | Контекстное меню | **частично** (pin/archive/delete в меню чата и архиве; batch нет) |
| Свайп-шорткаты | Панель справа | **нет** |
| Аппаратная клавиатура | Ctrl+Enter, Esc Esc, Enter-to-send | **частично** (Ctrl/Cmd+Enter, Esc Esc, настройка Enter-to-send с Shift+Enter) |
| Сворачивание процесса | Одна строка после turn | **есть** (activity block) |

## Модели и провайдеры

| Возможность | Freehand Android |
|---|---|
| Официальные, подписки, custom | **частично** (API-ключи, ChatGPT/Copilot вход, custom connections; Claude/DeepSeek account UI не копируется) |
| Группировка по каналам | **есть** |
| Добавление custom-провайдера | **есть** (Connections, presets, custom; выбор модели) |
| OpenAI/Anthropic/Responses протокол | **есть** (через upstream connections) |
| Fetch models при добавлении | **есть** (включая fallback OpenCode Go) |
| Ручной ввод ID | **есть** |
| Метаданные модели: context/max output/input/thinking | **нет** (нет в API upstream `/api/models`) |
| Тест соединения | **есть** (`Test` в Connections/Provider sheet) |
| Редактирование/удаление провайдера | **есть** (Connections) |
| Избранное/недавние | **есть** (per connection в SharedPreferences) |
| Fixed defaults / подтверждение сохранения | **частично** (last choice через активное connection; fixed defaults нет в upstream) |
| DeepSeek account/balance | **нет** (Plan limits показывает квоты провайдера/OpenCode Go) |
| ChatGPT/Claude subscription UI | **частично** (ChatGPT/Copilot sign-in; отдельного Claude subscription UI нет) |
| OpenCode Go/Console | **есть** (включая локальные патчи заголовка и discovery) |
| Провайдеры из web/конфига | **неприменимо** (Freehand хранит connections в своём профиле) |

## Настройки и внешний вид

| Возможность | Freehand Android |
|---|---|
| Тёмная/светлая/системная, accent | **есть** |
| Язык system/ru/en | **есть** |
| Chat text size | **есть** (90–130%) |
| 6 тем/обои/иконки/launch screen | **частично** (только accent-палитра; обоев/иконок нет) |
| Звуки и тактильность | **есть** |
| Анимации/refresh rate | **частично** (системное «убрать анимации» уважается через `AppMotion`; своих настроек нет) |
| Permissions: read/workspace/full | **нет** (в upstream нет permission presets) |
| Personalization/preferences | **нет** |
| Agent presets | **нет** |
| Web search key | **нет** |
| Notifications per event | **частично** (тумблеры «Ход завершён» и «Ошибки и остановки»; остальные события в upstream не приходят) |
| Performance modes | **нет** |
| Поиск по настройкам | **частично** (поиск по экранам настроек; без jump-to-row) |
| All features hub | **есть** (экраны + Workbench текущего чата) |
| Update checker/installer | **нет** (APK обновляется через GitHub Releases вручную) |

## Инфраструктура и устройства

| Возможность | Freehand Android |
|---|---|
| Локальный engine, auto-start, reset | **частично** (установка, автостарт, перезапуск/стоп, логи, phone storage; reset/uninstall нет) |
| Remote host SSH / DSH Remote | **частично** (ручное подключение к Freehand-серверу по URL+token; токен шифруется Android Keystore; SSH/DSH Remote нет) |
| Web mode | **нет** |
| Phone control (screen/tap/type) | **нет** |
| Floating bar / confirmations | **нет** |
| Shizuku/ADB | **нет** |
| Файлы, терминал | **есть** (workbench) |
| Workspaces, worktrees | **есть** |
| Schedules | **нет** |
| Subagents/teams | **нет** |
| Plugin system + native plugin UI | **частично** (Skills и MCP; плагинной системы DSH нет) |
| Sharing/replay/encrypted links | **частично** (Markdown/HTML export и share; replay/зашифрованных ссылок нет) |
| Export ZIP / share cards | **частично** (Markdown/HTML; ZIP/share cards нет) |
| Pets/companion/tavern/forum/bots | **неприменимо** (собственная экосистема dsh-go) |
| Diagnostics bundle/automatic analysis | **частично** (логи движка на устройстве; bundle/анализа нет) |
| Themes goldens/motion tests | **частично** (widget/screenshot-тесты рендерят экраны, без pixel-diff) |

## Что уже сделано из плана

- **M0 — селектор моделей:** каналы, карточки, поиск, effort, избранное, недавние,
  выбор из настроек, корректная смена подключения.
- **M1 — chat core:** send modes, очередь/send now/undo, настройка Enter-to-send,
  9 изображений, `/` и `@`, regenerate/edit последнего ответа, tool cards, стабильный
  скролл.
- **M2 — providers:** тест соединения, Connections UI, OpenCode Go/Console, fallback
  каталога, provider limits.
- **M3 — применимые части:** чтение ответа вслух, системный голосовой ввод,
  тумблеры уведомлений, размер текста, звуки/тактильность, поиск по настройкам,
  All features hub с Workbench активного чата.
- **Обновление движка:** vendored Freehand обновлён до upstream `0.1.5` (`a5e3ebe`),
  локальные патчи OpenCode Go сохранены и покрыты тестами.

## Приоритеты дальше

**P0 — ближайшее**
1. Пиксельные/golden-снимки ключевых экранов и widget-тесты новых настроек.
2. Кнопки изучения палитры `/` и `@` с клавиатуры (↑/↓/Enter/Esc).
3. Надёжный `reset runtime`/`uninstall runtime` с подтверждением (как в dsh-go).

**P1 — паритет по сценариям**
4. Фильтры чатов (Running) и контекстное меню pin/archive/delete в drawer; папки —
   только если появится поддержка в upstream Freehand.
5. Улучшенный voice UI: выбор системного голоса/языка, partial-результаты,
   индикация записи; звонки — отдельный проект.
6. Диагностический bundle (сжать логи + версии + манифест) и экспорт ZIP.
7. Улучшенный просмотр изображений (zoom/swipe/save/share).

**P2 — только в рамках upstream**
8. Approvals/permissions/plan mode/versions/folders — **не копировать**: в
   оригинальном Freehand для них нет API и модели исполнения. При необходимости
   сначала изменение upstream Freehand, затем UI.

## Что нельзя скопировать буквально

- dsh-go — клиент к DSH-хосту; Freehand — самодостаточный PRoot+Ubuntu+FreeHand.
  Экраны providers из engine config, DSH web, bots, pets/tavern/forum не имеют
  аналога в FreeHand.
- dsh-go использует `session/modelCatalog`; Freehand — REST `/api/*`, SSE и
  workbench-ручки. Любая новая функция должна идти через реальные `/api/*`
  Freehand, без подмены логики агента в Dart.
- Плагины, pets, tavern, forum, companion — экосистема dsh-go; для FreeHand
  аналогами остаются Skills/MCP/workspaces и локальные настройки.

## Как устроен dsh-go

- `app/lib/ui/**` — экраны по функциям: `chat`, `providers`, `engine_settings`,
  `phone`, `plugins`, `remote`, `pets`, `tavern`, `settings`, `onboarding`,
  `terminal`, `share`.
- `app/lib/state/**` — Riverpod-состояние; каталог моделей, выбранная модель, scope,
  настройки, кэш чтения, права, голос, уведомления.
- `packages/dsh_client/**` — транспорт к DSH-хосту; `app/lib/remote/**` — SSH/DSH
  Remote; `runtime/bridge/dsh-go-bridge` — мост к нативным возможностям.
- Каждый экран имеет widget/golden-тесты в `app/test/<модуль>/`; состояния
  loading/empty/error/read-only — часть контракта.
- Визуальный слой: `AppMotion`, `GlassSurface`, `Pressable`, `SmoothSize`,
  `TextScramble`, тёмные/светлые golden-снимки.

## Ключевые UX-принципы, которые перенесены/переносятся

1. Ничего не создаётся заранее: новый чат появляется только после первого сообщения.
2. Выбор модели применяется сразу; каналы — только фильтр, не смена модели.
3. У каждого действия есть видимое состояние: queued/steering, thinking, read-only,
   stale, failed; ошибка не выглядит как успех.
4. Процесс работы модели сворачивается, но остаётся доступным; финальный ответ — главный.
5. Composer — центр: модель, вложения, голос, команды, очередь.
6. Все destructive-действия подтверждаются; отмена видима.
7. Мобильная адаптивность: узкий/широкий экран, клавиатура, hardware keyboard, tablet.
