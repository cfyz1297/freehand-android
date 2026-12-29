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
| Вложения: фото/камера/файл | До 9, превью, лимиты | **частично** (до 8 изображений из галереи или камеры, 4 МБ — лимит upstream; JPEG/PNG/WebP проверяются и очищаются от метаданных, остальные форматы отклоняются; файлы — через `@`-пути; upstream принимает только изображения) |
| Просмотр изображений | Zoom, swipe, save/share | **есть** (полноэкранный просмотр, swipe по группе, double-tap zoom, save/share) |
| Голосовой ввод | Система/DeepSeek/модель | **частично** (установленный Android-сервис распознавания на выбор, partial-результаты, отмена, язык и предпочтение офлайн; без DeepSeek/модельного движка) |
| Озвучивание ответов | TTS, пропуск кода/таблиц | **частично** (Android TTS пропускает код, таблицы, inline-код и URL; язык System/English/Русский и конкретный установленный голос, включая сетевые голоса системного TTS; без DeepSeek/облачного TTS вне системы) |
| Голосовой звонок | Диалог, фон, approvals | **нет** |
| Генерация картинок/видео | Плагин, Create-режим | **нет** (зависит от плагинов DSH) |
| Очередь/steer/interrupt | Long-press send, send now/undo | **есть** |
| Вопросы и approvals | Карточки, allow once/chat, receipts | **частично** (структурированные вопросы модели: баннер над composer, варианты ответа, свой текст, Skip и отчёт черновиков; approvals в upstream Freehand нет) |
| Plan mode, permissions | Капсулы над composer | **нет** (в upstream Freehand нет permission presets; есть trust для папок) |
| `/` команды и `@` файлы | Палитра, навигация клавиатурой | **есть** (палитра команд и файлов; ↑/↓/Tab/Enter, Esc закрывает палитру первой) |
| Markdown/код/таблицы/математика | Полный рендер, copy | **есть** (GFM, код-блоки, таблицы, безопасные изображения; формулы `$...$`, `$$...$$`, `\(...\)`, `\[...\]` через `flutter_math_fork`; неподдерживаемый TeX показывается исходником, макро-определения не раскрываются, в таблицах `|` внутри формулы — `\|`, без автозагрузки картинок) |
| Tool cards | Сворачивание, изображения, diff | **частично** (сворачивание, статус, output, copy; изображения/diff — в workbench) |
| Artifacts | Preview PDF/office/image, share/save | **частично** (workbench: файлы, изображения, PDF, HTML; офисные форматы не рендерятся) |
| Diff изменений | Inline/полный, stage | **есть** (git panel/workbench) |
| Цитаты, копирование, выбор текста | Долгое нажатие | **есть** (кнопки Quote/Copy/Edit, SelectableText) |
| Regenerate / edit & resend | Версии ответов | **частично** (regenerate и edit последнего сообщения через rewind; in-place версий нет в upstream) |
| Повтор упавшего хода | Continue / Retry | **есть** (Try again продолжает упавший запрос с сохранёнными результатами инструментов; для старых ошибок без номера хода — откат к сообщению и повторная отправка с картинками) |
| Полноэкранный черновик | Удержание `+` | **есть** |
| Branch/fork | Отдельный чат | **есть** |
| Переключение версий | Previous/next | **нет** (upstream хранит ветки/rewind, а не версии) |
| Поиск по чатам | Глобальный | **есть** |
| Папки и фильтры | All/Running/Pending/Unread | **частично** (All/Running, проекты, pinned, архив, trash; папок и unread нет в upstream) |
| Pin/archive/delete batch | Контекстное меню | **частично** (pin/archive/delete в long-press меню drawer, меню чата и архиве; batch pin/archive/delete и экспорт выбранных в ZIP через Select; batch rename нет) |
| Свайп-шорткаты | Панель справа | **нет** |
| Аппаратная клавиатура | Ctrl+Enter, Esc Esc, Enter-to-send | **есть** (Ctrl/Cmd+Enter, Esc Esc, Enter-to-send с Shift+Enter, навигация в палитрах `/` и `@`) |
| Сворачивание процесса | Одна строка после turn | **есть** (activity block) |

## Модели и провайдеры

| Возможность | Freehand Android |
|---|---|
| Официальные, подписки, custom | **частично** (API-ключи, ChatGPT/Copilot вход, custom connections, смена/удаление ключей и «удалить все ключи»; Claude/DeepSeek account UI не копируется) |
| Группировка по каналам | **есть** |
| Добавление custom-провайдера | **есть** (Connections, presets, custom; выбор модели) |
| OpenAI/Anthropic/Responses протокол | **есть** (через upstream connections) |
| Fetch models при добавлении | **есть** (включая fallback OpenCode Go) |
| Ручной ввод ID | **есть** |
| Метаданные модели: context/max output/input/thinking | **нет** (нет в API upstream `/api/models`) |
| Тест соединения | **есть** (`Test` в Connections/Provider sheet; `Update models` сохраняет свежий список моделей) |
| Редактирование/удаление провайдера | **есть** (Connections; смена/удаление сохранённого ключа и обновление списка моделей) |
| Избранное/недавние | **есть** (per connection в SharedPreferences) |
| Fixed defaults / подтверждение сохранения | **частично** (last choice через активное connection; fixed defaults нет в upstream) |
| DeepSeek account/balance | **нет** (Plan limits показывает квоты провайдера/OpenCode Go) |
| ChatGPT/Claude subscription UI | **частично** (ChatGPT/Copilot sign-in; отдельного Claude subscription UI нет) |
| OpenCode Go/Console | **есть** (включая локальные патчи заголовка и discovery) |
| Провайдеры из web/конфига | **неприменимо** (Freehand хранит connections в своём профиле) |
| Смена подключения в середине диалога | **есть** (выбор модели из другого connection переносит разговор; активное подключение для новых чатов не меняется) |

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
| Notifications per event | **частично** (тумблеры «Ход завершён» и «Ошибки и остановки»; постоянное уведомление движка с кнопкой Stop; остальные события в upstream не приходят) |
| Performance modes | **нет** |
| Поиск по настройкам | **есть** (по строкам и экранам; переход и прокрутка к выбранной строке) |
| All features hub | **есть** (экраны + Workbench текущего чата) |
| Update checker/installer | **частично** (проверка последнего GitHub-релиза и переход на его страницу; APK ставится вручную) |

## Инфраструктура и устройства

| Возможность | Freehand Android |
|---|---|
| Локальный engine, auto-start, reset | **есть** (установка, автостарт, перезапуск/стоп, логи, phone storage; reset среды с сохранением данных и удаление локальных данных с подтверждением) |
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
| Export ZIP / share cards | **частично** (Markdown/HTML/ZIP лога; PNG-карточка одного ответа в light/dark: вопрос, Markdown/формулы, модель, дата, брендинг; секреты и локальные пути редактируются, ответ до 4000 символов/80 строк; длинный ответ показывается plain-text фрагментом; нет QR, 5 шаблонов, файлов/плагинов и карточки всей переписки) |
| Pets/companion/tavern/forum/bots | **неприменимо** (собственная экосистема dsh-go) |
| Diagnostics bundle/automatic analysis | **частично** (ZIP с версиями, состоянием runtime, редакцией токенов, локальным разбором известных ошибок и кнопкой Ask AI для отправки очищенного снимка в новый чат; автоотправки нет) |
| Themes goldens/motion tests | **есть** (5 светлых и 5 тёмных экранов сверяются с `docs/screenshots` с пиксельным допуском; motion-тесты `AppMotion`/`FadeSlideIn` есть) |

## Что уже сделано из плана

- **M0 — селектор моделей:** каналы, карточки, поиск, effort, избранное, недавние,
  выбор из настроек, корректная смена подключения.
- **M1 — chat core:** send modes, очередь/send now/undo, настройка Enter-to-send,
  8 изображений, `/` и `@`, regenerate/edit последнего ответа, tool cards, стабильный
  скролл.
- **M2 — providers:** тест соединения, Connections UI, OpenCode Go/Console, fallback
  каталога, provider limits.
- **M3 — применимые части:** чтение ответа вслух, системный голосовой ввод,
  тумблеры уведомлений, кнопка Stop в постоянном уведомлении, размер текста,
  звуки/тактильность, поиск по настройкам, All features hub с Workbench активного чата.
- **Обновление движка:** vendored Freehand обновлён до upstream `0.2.1` (`7796539`),
  локальные патчи OpenCode Go сохранены и покрыты тестами; структурированные вопросы
  выведены в интерфейс Android.
- **Продолжение паритета:** клавиатура палитр, reset/uninstall runtime, фильтр Running и
  меню чатов, conflict-safe rewind, ZIP-экспорт/диагностика, улучшенный image viewer,
  partial-голос, Try again для упавшего хода, тёмные/светлые pixel-снимки, motion-тесты,
  выбор системного голоса и сервиса распознавания, update checker и Ask AI в диагностике;
  выбранное усилие применяется к служебным запросам названия/подсказки и к следующему
  вызову модели при смене во время ответа.

## Приоритеты дальше

**P1 — паритет по сценариям**
1. Улучшенный voice UI: DeepSeek/модельные движки распознавания и облачные голоса,
   выходящие за системный Android TTS; звонки — отдельный проект.
2. Папки и batch pin/rename/share — только если появится поддержка в upstream Freehand.
3. Метаданные моделей (context/cost/input/thinking), когда upstream расширит `/api/models`.

**P2 — только в рамках upstream**
7. Approvals/permissions/plan mode/versions/folders — **не копировать**: в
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
