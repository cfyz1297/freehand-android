# dsh-go: разбор для Freehand Android (актуальное состояние)

Источник: `ccch1mneyyy/dsh-go` (проверено на commit `99185ce`), каталог `app/lib`,
`docs/guide/en/*`, `app/test/*`. Цель — повторить пользовательские возможности и
качество взаимодействия в самодостаточном Freehand, не подменяя логику
оригинального агента и не ломая его API.

## 1. Архитектура dsh-go и Freehand

```
dsh-go:     Flutter/Riverpod UI -> dsh_client (session/modelCatalog) -> DSH host
Freehand:   Flutter/Provider UI -> REST /api/* + SSE -> свой PRoot+FreeHand
            Kotlin: runtime install/start, PRoot, service, TTS/Speech, Keystore
```

Ключевые отличия:

- dsh-go — клиент к DSH-хосту (Web/SSH/Remote); Freehand — самодостаточный
  PRoot+Ubuntu+Python+FreeHand на телефоне.
- dsh-go имеет собственную экосистему (плагины, pets, tavern, forum, bots);
  Freehand использует skills/MCP/workspaces и не должен копировать их буквально.
- Всё, что делает Freehand Android, должно проходить через реальные API
  upstream Freehand (`/api/state`, `/api/models`, `/api/sessions/...`,
  `/api/workbench/...`); клиентские улучшения (UI, настройки, голос, уведомления)
  допустимы, если не противоречат этому контракту.

## 2. Что уже есть в Freehand Android

### Shell и чат

- Drawer с поиском, активностью, расходом, pinned, проектами, архивом, trash,
  настройками и статусом движка; широкий экран — постоянный drawer.
- Новый чат создаётся только после первого сообщения; черновик проекта, модели и
  effort сохраняется до отправки.
- Composer: модель/effort (каталог по каналам, поиск, избранное/недавние,
  мгновенное применение), вложения-изображения до 9×4 МБ, палитра `/` команд и
  `@` файлов, голосовой ввод (`SpeechRecognizer`), send modes Steer / Interrupt /
  Queue, очередь Send now/Undo, Ctrl/Cmd+Enter и Esc Esc, настройка Enter-to-send
  с Shift+Enter.
- Streaming: мысли, tool cards (сворачивание, статус, output, copy), shell cards,
  activity block, остановка/interrupt, ошибки и retry, подсказки.
- Сообщения: Markdown/GFM (код, таблицы, безопасные изображения и формулы
  `$...$`/`$$...$$`/`\(...\)`/`\[...\]`), copy, quote, select, Read aloud
  (Android TTS), regenerate последнего ответа, edit последнего сообщения, branch.
- Сообщения: полноэкранный черновик по удержанию `+`, Try again для упавшего хода,
  conflict-safe rewind с предпросмотром файлов и Put them back; share card ответа
  (PNG light/dark, вопрос + Markdown/формулы, редакция секретов и путей).
- Сессии: rename, pin, archive, delete/trash, rewind (conversation/code/both),
  context модели, экспорт/шеринг Markdown и HTML, branch.
- Workbench: файлы, изображения, PDF/HTML, изменения, git (ветки/worktrees/diff/
  stage/commit/fetch/pull/push/stash), терминал, запуск скриптов.

### Модели, провайдеры, настройки

- Ключи OpenAI/Anthropic/OpenRouter/Gemini/DeepSeek/Kimi и других через upstream;
  ChatGPT/Copilot sign-in; OpenCode Go/Console с локальными патчами; Ollama/LM
  Studio и любые OpenAI-совместимые connections; тест соединения, добавление,
  редактирование и удаление connection, fallback каталога OpenCode Go;
  `Models & keys` позволяет сменить/удалить отдельный API-ключ или sign-in,
  удалить все сохранённые ключи и обновить список моделей connection.
- Настройки: тема (system/light/dark), accent, язык system/ru/en, размер текста
  чата, звуки, тактильность, рассуждения, уведомления по событиям (finished/error),
  Enter-to-send, поиск по экранам настроек, All features hub с Workbench активного
  чата, логи движка, диагностический ZIP, поиск по строкам с переходом, перезапуск/стоп, reset среды с
  сохранением данных, удаление локальных данных с подтверждением, phone storage.
- Skills (создание/редактирование/удаление) и MCP-серверы (добавление/удаление,
  инструменты), Plan limits (квоты провайдера и OpenCode Go usage).
- Ручное подключение к удалённому Freehand-серверу по URL+token; токен хранится
  зашифрованным ключом Android Keystore (`TokenVault`), старый plaintext-ключ
  мигрируется при первом запуске.

### Инфраструктура

- Локальный PRoot runtime: установка rootfs, 4 режима запуска с fallback,
  foreground service, персистентные ошибки/логи, phone storage `/sdcard`.
- Runtime ставит pinned optional-колёса Copilot SDK и Google auth для
  заявленных сценариев входа; OpenCode-заголовок покрыт тестом.
- Сборка: `runtime/build_runtime.py` с pinned SHA для Ubuntu/CPython/PRoot,
  pinned Python wheels с `--require-hashes`; CI analyze/test + APK.

## 3. Осознанные отличия и ограничения

- **Approvals/questions/permissions/plan mode** — в оригинальном Freehand нет
  интерактивного approval-API и permission presets; копировать UI dsh-go нельзя.
  В Freehand есть trust-подтверждение папки при создании сессии.
- **Версии ответов, папки, unread, Pending/Unread фильтры** — upstream хранит
  rewind/branch и pinned/archive, а не версии и папки. Возможны только честные
  partial-аналоги.
- **Вложения-файлы** — upstream `/api/sessions/<id>/message` принимает только
  изображения и picture-ссылки; файлы модели доступны через рабочую папку и `@`.
- **Метаданные модели (context/cost/input)** — `/api/models` upstream отдаёт
  id/label/description; остальное недоступно без изменения upstream.
- **Голосовые звонки, image/video generation, phone control, web mode, schedules,
  subagents, plugins, replay/encrypted links** — отдельные крупные подсистемы
  dsh-go/DSH; для FreeHand нужны либо upstream-механизмы, либо отдельные проекты.

## 4. Сквозные требования

- **Состояния**: loading, empty, error, offline, busy, queued, stopping, failed —
  у каждого свой вид и действие; ошибка не выглядит как успех.
- **Безопасность**: fail-closed, подтверждение destructive, секреты только в
  приватном хранилище (или шифрованно в Keystore), никаких ключей в логах.
- **Доступность**: semantics, размер текста, reduced motion, hardware keyboard.
- **Локализация**: en/ru, ключевые строки через `tr(context, en, ru)`.
- **Тесты**: unit для логики/парсеров, integration для API на реальном
  `freehand web`, widget/screenshot-тесты и source-regression для проводки.
- **Производительность**: ленивые списки, кэш каталога, без rebuild всего чата.

## 5. Следующие батчи

**Batch A — надёжность и тесты**
- Widget-тесты новых настроек (Enter-to-send, уведомления, голосовая кнопка),
  обновление screenshot-снимков, проверка миграции токена.
- Светлые и тёмные pixel-снимки и motion-тесты уже есть; добавлять новые при
  изменении ключевых экранов.

**Batch B — UX чата и списка**
- Папки и batch pin/rename/share — только при поддержке upstream.
- Голос: облачные/модельные движки распознавания и облачные голоса.

**Batch C — движок и диагностика**
- ИИ-разбор через Ask AI уже есть; остаётся автоматическая отправка отчёта.
- Метаданные моделей (context/cost/input/thinking), когда upstream расширит API.

**Batch D — только через upstream**
- Если понадобятся approvals/permissions/plan mode/versions/folders — сначала
  изменение upstream FreeHand и его API, затем UI в Android-клиенте. До этого
  не имитировать их в Dart.
