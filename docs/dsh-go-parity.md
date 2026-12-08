# dsh-go parity map

Источник: `ccch1mneyyy/dsh-go`, изучены `docs/guide/en/*` (полный указатель функций),
`app/lib/ui/**`, `app/lib/state/**`, `app/lib/plugins/**`, `app/lib/remote/**`,
`app/lib/phone/**`, `app/test/**` (тесты и golden-снимки). Ниже — вся публичная
функциональность dsh-go и текущее состояние Freehand Android.

Статусы: **есть** — работает; **частично** — базовая версия; **нет** — отсутствует;
**неприменимо** — завязано на DSH-хост/облако dsh-go.

## Чат

| Возможность dsh-go | Поведение | Freehand |
|---|---|---|
| Новый чат по первому сообщению | Пустой чат не создаётся | есть |
| Модель в composer/заголовке | Открывает Choose model, tap применяет сразу | есть в 0.3.4 |
| Каналы провайдеров в селекторе | Пилюли провайдеров, карточки моделей | есть в 0.3.4 |
| Поиск моделей | По имени/ID | есть в 0.3.4 |
| Thinking effort | Пилюли под моделями, tap применяет | есть |
| Избранное/недавние модели | По каждому каналу | **нет** |
| Метаданные модели | Контекст, цена, input, thinking | **частично** (label/description) |
| Новые чаты: last choice / fixed default | Настройка на хосте | **частично** (default connection) |
| Вложения: фото/камера/файл | До 9, превью, лимиты | **частично** (изображения/файлы) |
| Просмотр изображений | Zoom, swipe, save/share | **частично** |
| Голосовой ввод | Система/DeepSeek/модель | **нет** |
| Озвучивание ответов | TTS, пропуск кода/таблиц | **нет** |
| Голосовой звонок | Диалог, фон, approvals | **нет** |
| Генерация картинок/видео | Плагин, Create-режим | **нет** |
| Очередь/steer/interrupt | Long-press send, send now/undo | **частично** (queue) |
| Вопросы и approvals | Карточки, allow once/chat, receipts | **частично** |
| Plan mode, permissions | Капсулы над composer | **нет** |
| `/` команды и `@` файлы | Палитра, навигация клавиатурой | **частично** |
| Markdown/код/таблицы/математика | Полный рендер, copy | **частично** |
| Tool cards | Сворачивание, изображения, diff | **частично** |
| Artifacts | Preview PDF/office/image, share/save | **частично** |
| Diff изменений | Inline/полный, stage | **есть** (git panel) |
| Цитаты, копирование, выбор текста | Долгое нажатие | **частично** |
| Regenerate / edit & resend | Версии ответов | **нет** |
| Branch/fork | Отдельный чат | **есть** (session sheet) |
| Переключение версий | Previous/next | **нет** |
| Поиск по чатам | Глобальный | **есть** |
| Папки и фильтры | All/Running/Pending/Unread | **нет** |
| Pin/archive/delete batch | Контекстное меню | **частично** |
| Свайп-шорткаты | Панель справа | **нет** |
| Аппаратная клавиатура | Ctrl+Enter, Esc Esc | **нет** |
| Сворачивание процесса | Одна строка после turn | **частично** |

## Модели и провайдеры

| Возможность | Freehand |
|---|---|
| Официальные, подписки, custom | **частично** (ключи/подписки, custom) |
| Группировка по каналам | **есть в 0.3.4** |
| Добавление custom-провайдера | **частично** |
| OpenAI/Anthropic/Responses протокол | **есть** (openai-chat/responses/anthropic) |
| Fetch models при добавлении | **есть** (OpenCode dialog) |
| Ручной ввод ID | **есть** |
| Метаданные модели: context/max output/input/thinking | **нет** |
| Тест соединения | **нет** |
| Редактирование/удаление провайдера | **есть** (Connections) |
| Избранное/недавние | **нет** |
| Fixed defaults / подтверждение сохранения | **нет** |
| DeepSeek account/balance | **нет** |
| ChatGPT/Claude subscription UI | **частично** (ChatGPT) |
| OpenCode Go/Console | **есть** |
| Провайдеры из web/конфига | **неприменимо** |

## Настройки и внешний вид

| Возможность | Freehand |
|---|---|
| Тёмная/светлая, accent | **есть** |
| Язык system/ru/en | **есть** |
| Chat text size | **нет** |
| 6 тем/обои/иконки | **частично** |
| Звуки и тактильность | **нет** |
| Анимации/refresh rate | **нет** |
| Permissions: read/workspace/full | **нет** |
| Personalization/preferences | **нет** |
| Agent presets | **нет** |
| Web search key | **нет** |
| Notifications toggle per event | **частично** |
| Performance modes | **нет** |
| Поиск по настройкам | **нет** |
| All features hub | **нет** |
| Update checker/installer | **нет** |

## Инфраструктура и устройства

| Возможность | Freehand |
|---|---|
| Локальный engine, auto-start, reset | **есть** (старт/повтор, логов) |
| Remote host SSH / DSH Remote | **частично** (подключение к серверу вручную) |
| Web mode | **нет** |
| Phone control (screen/tap/type) | **нет** |
| Floating bar / confirmations | **нет** |
| Shizuku/ADB | **нет** |
| Файлы, терминал | **есть** |
| Workspaces, worktrees | **есть** |
| Schedules | **нет** |
| Subagents/teams | **нет** |
| Plugin system + native plugin UI | **нет** (есть skills/MCP) |
| Skills/MCP | **частично** |
| Sharing/replay/encrypted links | **нет** |
| Export ZIP / share cards | **частично** (share Markdown/HTML) |
| Pets/companion/tavern/forum/bots | **нет** (неприменимо к FreeHand) |
| Diagnostics bundle/automatic analysis | **частично** (engine log) |
| Themes goldens/motion tests | **частично** (screenshot tests) |

## Приоритеты для Freehand

**P0 — без этого приложением неудобно пользоваться**
1. Модель/подключение: групповой селектор, корректная маршрутизация, избранное и недавние.
2. Composer: очередь/steer, вложения, команды, блокировка при смене подключения.
3. Чат: нормальные tool cards, markdown/код, копирование, поиск, стабильный скролл.
4. Настройки: модель по умолчанию, тексты, уведомления, поиск.

**P1 — паритет по основным сценариям**
5. Метаданные моделей и тест ключа.
6. Вопросы/approvals и permissions.
7. Версии ответов, regenerate, edit & resend.
8. Папки/фильтры чатов, пин/архив/удаление.
9. Внешний вид: размер текста, темы, motion.
10. Экспорт/шаринг и диагностика.

**P2 — уникальные возможности dsh-go**
11. Голос/TTS/звонки, phone control, web mode, sharing/replay.
12. Plugins, schedules, subagents, remote hosts.
13. Pets/tavern/forum/bots — только если нужны FreeHand.

## Что нельзя скопировать буквально

- dsh-go — клиент к DSH-хосту (Web/SSH/Remote), Freehand — самодостаточный PRoot+FreeHand.
  Часть экранов (providers из engine config, DSH web, bots) не имеет аналога в FreeHand.
- dsh-go использует собственный протокол `session/modelCatalog`; FreeHand — REST
  `/api/models`, `/api/workbench/connections`, `/api/workbench/connection-models`.
- dsh-go-плагины, pets, tavern, forum, companion — собственная экосистема. Для FreeHand
  нужны отдельные аналоги, а не копирование кода.

## Как устроен dsh-go

- `app/lib/ui/**` — экраны по функциям: `chat`, `providers`, `engine_settings`, `phone`,
  `plugins`, `remote`, `pets`, `tavern`, `settings`, `onboarding`, `terminal`, `share`.
- `app/lib/state/**` — Riverpod-состояние; каталог моделей, выбранная модель, scope,
  настройки, кэш чтения, права, голос, уведомления.
- `packages/dsh_client/**` — транспорт к DSH-хосту и модели протокола; `app/lib/remote/**`
  — SSH/DSH Remote; `runtime/bridge/dsh-go-bridge` — мост к нативным возможностям.
- Каждый экран имеет widget/golden-тесты в `app/test/<модуль>/`; состояния
  loading/empty/error/read-only — часть контракта, а не исключение.
- Визуальный слой: собственные `AppMotion`, `GlassSurface`, `Pressable`, `SmoothSize`,
  `TextScramble`, тёмные/светлые golden-снимки, l10n с паритетом en/zh.

## Ключевые UX-принципы, которые надо перенести

1. Ничего не создаётся заранее: новый чат появляется только после первого сообщения.
2. Выбор модели применяется сразу; каналы — только фильтр, не смена модели.
3. У каждого действия есть видимое состояние: queued/steering, thinking, read-only,
   stale, failed; ошибка не выглядит как успех.
4. Процесс работы модели сворачивается, но остаётся доступным; финальный ответ — главный.
5. Composer — центр: модель, вложения, команды, очередь, approvals, permissions.
6. Все destructive-действия подтверждаются; отмена видима 4 секунды.
7. Мобильная адаптивность: узкий/широкий экран, клавиатура, hardware keyboard, tablet.

## План внедрения

**M0 — селектор моделей** (0.3.4–0.3.5): каналы, карточки, поиск, effort, избранное,
недавние, выбор в настройках, корректная смена подключения.

**M1 — chat core**: очередь/steer/interrupt, вложения, команды `/` и `@`, версии
ответов, regenerate/edit, нормальные tool cards и markdown, стабильный скролл.

**M2 — models/providers**: метаданные моделей, тест ключа, fixed defaults, поиск
настроек, форма провайдера с моделями и thinking.

**M3 — appointments**: permissions/approvals, questions, plan mode, folders/filters,
message menus, swipe shortcuts, hardware keyboard.

**M4 — surroundings**: appearance (text size/themes/motion), notifications per event,
voice/TTS, export/share, diagnostics bundle, update checker.

**M5 — advanced**: remote hosts, plugins, schedules, subagents, phone control, web mode,
sharing/replay. Для FreeHand часть заменяется его собственными skills/MCP/workspaces.
