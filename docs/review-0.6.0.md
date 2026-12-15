# Кодовое ревью и повторные проверки 0.6.0

Дата: 2026-12-15, дополнено 2026-12-16. Рабочее дерево 0.6.0 (33) перед релизом v0.6.0. Security-часть — в `docs/security-review-0.6.0.md`.

Ревью проводилось в два прохода: независимый аудит безопасности и независимый аудит корректности по всему незакоммиченному диффу, затем два повторных прохода по исправлениям. Ниже — подтверждённые баги, которые исправлены, и что осталось непроверенным.

## Исправленные баги

| Область | Что было не так | Исправление |
|---|---|---|
| Редактирование последнего сообщения | `editLast` отправлял `rewind(n - 1)` и скрывал кнопку для сообщения 0 — откат удалял лишний предыдущий обмен | `rewind(n)`, кнопка доступна для `n = 0`; тест `editLast` в `retry_test.dart`. |
| Неудачный retry/regenerate/edit | После успешного rewind и ошибки отправки текст и картинки терялись | `DraftRecovery` возвращает текст и stored-картинки в композер; при ошибке самого rewind черновик не дублируется; существующий черновик сохраняется (восстановленный текст добавляется через `mergeRecoveredDraft`), лимит 9 вложений; тесты в `retry_test.dart`, `draft_text_test.dart`. |
| Композер | Текст очищался до ответа сервера и при ошибке терялся; двойное нажатие могло отправить сообщение дважды | `Composer` ждёт `onSend`, держит `_sending`-блокировку и очищает текст только после успеха; `ChatScreen` пробрасывает ошибку и проверяет `mounted`; тесты в `widget_test.dart`. |
| Reading voice / TTS | При ошибке инициализации TTS `voices()` навсегда ждал ответа | `VoiceBridge.initFinished` возвращает пустой список после ошибки/остановки. |
| Batch-выбор сессий | Скрытые фильтром/исчезнувшие сессии оставались выбранными; частичная ошибка оставляла выбор и не вызывала `onSessionRemoved` | Выбор чистится при изменении overview и фильтра; успешные id убираются по одному и уведомляют UI, после попытки выбор сбрасывается, действия блокируются на время batch; тест в `session_drawer_test.dart`. |
| Голосовой ввод | Устаревшие partial-результаты после отмены могли попасть в новый диктант; повторный запрос разрешения во время открытого диалога ломал новый listen | `SpeechBridge`: generation-токен отменяет старые callbacks; каждому запросу разрешения выдаётся свой requestCode (`pendingPermissionCode`), так что отмена и повторный запрос не путают результаты. |
| Update checker | Некорректный тег считался «up to date»; prerelease-порядок был неверным (включая `alpha`/`alpha.1` и numeric/alphanumeric) | Строгая проверка формы тега, SemVer-сравнение с исправленным порядком; тесты в `update_checker_test.dart`. |
| Reconnect/dispose | Таймер reconnect и stream-callbacks могли вызвать `notifyListeners` после `dispose` и снова запланировать reconnect | Проверки `_closed` после всех await и в callbacks; `_closed` больше не сбрасывается в `_listen`. |
| Rewind из меню сессии | Текст откатанного сообщения не возвращался в композер (web-клиент возвращает) | `showSessionSheet` передаёт `text`/`pictures` в `ChatScreen`, черновик восстанавливается с проверкой вложений. |
| Галерея изображений | Одинаковые имена файлов давали дублирующиеся `ValueKey` | Ключ включает индекс страницы. |
| HomeShell | После await в отправке черновика не проверялся `mounted` | Проверки `mounted` после каждого await. |
| Share card (диалог) | Диалог можно было закрыть во время создания PNG: возможен повторный `pop()` и шаринг после закрытия | `barrierDismissible: false`, `PopScope(canPop: !_busy)`, disabled close, проверка `mounted`/`isCurrent` после capture и перед pop; тест в `share_card_test.dart`. |
| Share card (усечение) | Обрезка 6000 символов могла разрезать Markdown/формулу, а 3000 строк давали неограниченную высоту bitmap | Лимиты 4000 символов/80 строк, title/question/model отдельно; усечённый или обезличенный ответ рендерится plain-text; захват ограничен 6000 px и 12M пикселей; тесты на усечение и plain-text. |
| Markdown/математика | Многострочные `$$...$$`/`\[...\]` с содержимым на строке открытия не распознавались; ценовые диапазоны `$5-$10` принимались за формулу; длинная inline-формула не влезала в экран | Блоки принимают содержимое на открывающей/закрывающей строках; после `$` запрещена следующая цифра для диапазонов; inline-формула масштабируется `FittedBox(scaleDown)`; блок валидируется до сдвига парсера; индентация 4+ пробелов остаётся кодом; тесты в `markdown_math_test.dart`. |
| Markdown/безопасность | TeX-макросы могли рекурсивно раздувать дерево токенов; пустой/слишком длинный блок проглатывался после `advance` | Макро-определения отклоняются, `maxExpand: 200`, лимиты 2000/4000; блок проверяется до потребления; регрессионные тесты добавлены. |
| Ask AI | Тест проверял только строки в исходниках; при ошибке первой отправки оставалась пустая сессия | `startDiagnosticsChat` удаляет созданный пустой чат при ошибке и обновляет состояние; поведенческие тесты в `diagnostics_chat_test.dart` (успех и ошибка). |
| Смена сервера / ручное подключение | При ошибке `connectManual` новый токен/URL оставались сохранёнными, active sheet закрывался как при успехе, старые `ChatController` могли продолжать работать с закрытым клиентом; `disconnect` не отменял in-flight `_connect` | `connectManual` резервирует подключение поколением, сохраняет токен/URL до ping, при обычной ошибке откатывает их и `error/ready`, при отмене очищает credentials; `_connect` проверяет generation после ping/refresh, закрывает/восстанавливает клиент и считает ошибку refresh отказом; `disconnect`/`dispose` инвалидируют поколение; `logoutManual` сбрасывает `runtime` без URL/токена. |
| Создание сессии | При смене клиента во время `createSession` возможен чат, привязанный к чужому серверу/закрытому клиенту, или NPE; `chatFor` запускал `load()` дважды | `createSession` проверяет `identical(client, api)` после создания, загрузки истории и refresh, удаляет/диспозит созданный чат при гонке; `loadImmediately: false` оставляет один `load()`; `startDiagnosticsChat` удаляет сессию через `chat.api`. |
| HomeShell / палитра | При очистке active chat оставались команды/файлы/черновик старого сервера; смена сервера без активного чата не сбрасывала draft; поздние ответы `_loadPalette` и `_queryFiles` могли перезаписать новый контекст; `_sessionRemoved` не сбрасывал палитру | Общий `_clearActiveChat` сбрасывает чат, палитру и draft при смене/удалении; `_syncActiveChat` отслеживает и `activeChat`, и identity `app.api`; поколения палитры и file-запросов отбрасывают устаревшие ответы; `_sendDraft` после каждого await проверяет клиент и чат; `_queryFiles` не перезаписывает новый результат старым. |
| Refresh / dispose | `refresh` мог применить `overview/settings/models` старого сервера; частичный сбой после присваивания `overview/settings` оставлял смешанное состояние; dispose не инвалидировал in-flight refresh/connect | `refresh` применяет снимок только после успешных overview/settings/models и проверяет `identical(client, api)` после каждого await; `dispose` увеличивает generation, обнуляет клиент и не допускает уведомлений после освобождения. |

## Финальное полное ревью (2026-12-16)

После достижения покрытия >80% проведено повторное полное ревью текущего дерева: весь незакоммиченный дифф, новые тесты, Kotlin-установщик, Python-сборка, CI/release-workflow и документация. Подтверждённые находки ревью:

| Область | Что было не так | Исправление |
|---|---|---|
| `SearchScreen` | Не было защиты от устаревших ответов: медленный старый запрос мог перезаписать результаты нового или очищенного поля, а при смене сервера — заполнить экран данными старого; старые результаты оставались кликабельными во время загрузки | Добавлены generation-счётчик и проверка identity `app.api`; старые `_hits/_projects` очищаются при старте запроса; при отсутствии клиента показывается ошибка. Тест с двумя управляемыми ответами в `settings_extra_screens_test.dart`. |
| Контроллеры диалогов/листов | Ручные `TextEditingController.dispose()` после `showDialog` могли освобождать контроллер во время анимации закрытия, а `connect_server_sheet` не освобождал контроллеры вовсе | Добавлен `ControlledDialog`, который владеет контроллерами и освобождает их в `State.dispose`; применён в MCP/skills/connections/provider/pickers/session_sheet/git_panel/connect sheet. |
| Очистка поиска | Ошибка не сбрасывалась при очистке поля | Пустой запрос теперь сбрасывает `_error`; покрыто тестом. |
| Документация | Числа тестов, покрытия и порогов в `TESTING.md`/`CONCERNS.md`/`CONVENTIONS.md`/`STACK.md`/CHANGELOG/review-отчётах устарели после добавления UI-тестов | Все отчёты обновлены под финальные 246 Flutter-тестов и 82.1% покрытия; пороги подняты до 80/85/80/65. |

## Новые/усиленные тесты

- `markdown_image_test.dart` — картинки из ответа не загружаются автоматически, `file:`/`http:`-схемы блокируются.
- `runtime_bridge_test.dart` и `catalog_test.dart` — нативные MethodChannel-ветки, ошибки/отсутствие плагина, reset/token/logs, OpenCode Go fallback catalog; `tools/test_check_coverage.py` — парсер lcov и пороги гейта.
- `share_card_test.dart` — редакция секретов/путей/URL, Markdown-обфускация, лимиты, PNG-захват, блокировка закрытия, ошибка шаринга, кнопка Share.
- `chat_controller_test.dart` — `send`/interrupt/image-only/ошибки, `unqueue`/`configure`/`rename`/`shell`, live-события, reconnect после ошибки/конца потока, создание сессии с одним `load()`.
- `state_lifecycle_test.dart` — успешное и неудачное ручное подключение, отмена во время logout, смена клиента в `createSession`, устаревший refresh, dispose во время refresh, сброс и гонки палитры/file-запросов в HomeShell, включая смену сервера без активного чата.
- `api_client_test.dart` — типизированный `configure` возвращает обновлённый `SessionState`.
- `markdown_math_test.dart` — inline/block-формулы, `\(...\)`/`\[...\]`, многострочные opener/closer, валюта и диапазоны, код/escape/indentation, пустые/сверхдлинные и незакрытые блоки, рекурсивные макросы, GFM-таблица, узкий экран.
- `server_url_test.dart`, `url_utils_test.dart` — HTTPS/loopback-политика, креды в URL, внешние ссылки.
- `diagnostics_test.dart` — расширенные формы секретов; `diagnostics_chat_test.dart` — Ask AI success/failure.
- `retry_test.dart` — `editLast(n=0)`, DraftRecovery и отсутствие дубля при ошибке rewind.
- `draft_text_test.dart` — слияние восстановленного текста с уже набранным черновиком.
- `update_checker_test.dart` — некорректные теги, prerelease-порядок.
- `widget_test.dart` — сохранение черновика при ошибке и защита от двойной отправки.
- `session_drawer_test.dart` — сброс выбора при фильтре Running.
- `app_state_reset_test.dart` — очистка ручного токена при удалении всех данных, fail-closed миграция.
- `camera_test.dart` — захват фото, безопасное имя, пустые/отменённые данные, восстановление потерянного результата после перезапуска Activity.
- `batch_state_test.dart` — частичная ошибка batch archive/delete: успешные id сообщаются, ошибка пробрасывается.
- `export_zip_test.dart` — batch ZIP выбранных чатов и уникальные имена при совпадающих заголовках.
- `image_metadata_test.dart` — удаление EXIF/text-метаданных JPEG/PNG/WebP и сохранение данных изображения; malformed-байты отклоняются.
- `image_metadata_test.dart` — JPEG обязан иметь SOS и EOI; метаданные после EOI и между progressive-сканами удаляются, усечённый JPEG отклоняется.
- Метаданные: сохранение EXIF Orientation, ICC/Adobe-сегментов, очистка VP8X-флагов WebP, удаление trailing-данных PNG; неизвестные и malformed форматы отклоняются fail-closed.
- Камера: `image_picker` 1.2.4, `capturePhoto`/`recoverLostCameraImages`, меню «Галерея / Сделать фото», повторная проверка лимита 9 после await, удаление временного файла камеры после чтения; long-press `+` по-прежнему открывает полноэкранный черновик.
- Добавлены widget/unit-тесты для `settings_data_screens_test.dart` (Archived/Trash/Workspaces/Usage), `settings_extra_screens_test.dart` (Search/AllFeatures/MCP/Skills), `limits_connections_screens_test.dart`, `workbench_screens_test.dart` (Files/Changes/Git/Terminal), `provider_sheet_test.dart`, `model_catalog_test.dart`, `pickers_test.dart`, `session_sheet_test.dart`, `onboarding_connect_test.dart`, `activity_screen_test.dart`, `api_client_more_test.dart` и `chat_timeline_extra_test.dart`; общие фикстуры вынесены в `app/test/support/screen_test_helpers.dart`.
- `batch_regression_test.dart` расширен source-guard'ами для Kotlin `deleteTree`/`ensureDirectoryNoFollow` и release-workflow (signing secrets только в signing-шагах, обязательный fingerprint, точное сравнение). Для длинных листов/листов используется `useLargeScreen`; это тестовая настройка, а не изменение поведения приложения.

## Остатки и непроверенное

- Нет Android SDK/устройства: Kotlin (`RuntimeInstaller`, `SpeechBridge`, `VoiceBridge`, `RuntimeController`) проверен только чтением и source-regression тестами; компиляция — в CI.
- Поведенческий тест `SettingsScreen` → Ask AI → активный чат добавлен (`settings_dialogs_test.dart`); связка `popUntil → HomeShell activeChat` по-прежнему проверяется только строково и на устройстве/эмуляторе.
- Нет unit-тестов на Kotlin-мосты; permission-диалог и TTS-движки проверяются только на устройстве.
- Покрытие Dart-кода по `flutter test --coverage` — 82.1% строк (6745/8215; core 89.7%, data 94.0%, state 70.1%); CI блокирует падение ниже 80%/85%/80%/65%. Новые widget-тесты покрывают provider/session/model/workbench sheets, settings data screens, pickers, onboarding и activity; крупные остаточные пробелы — `chat_screen.dart` (33.8%), `home_shell.dart` (41.0%), `app_state.dart` (62.0%) и длинные экраны.
- `session_drawer_test` не покрывает частичную ошибку batch на уровне `AppState` (тесты проверяют успешный путь и сброс выбора); поведение `archiveSessions/deleteSessions` с `onRemoved` покрыто только косвенно.
- Batch pin покрыт тестами `AppState.pinSessions` (частичная ошибка) и меню drawer; в multi-select dsh-go batch rename отсутствует (проверено по `sessions_drawer.dart`), batch share не добавлялся.
- Batch export делит выбранные чаты на `.md`/`.html` внутри одного ZIP и шарит его; ошибки экспорта показываются snackbar, выбор сохраняется для повтора и сбрасывается только после успешного share. UI-шаринг через системный share sheet не проверялся в widget-тесте (платформенный вызов).
- Pin-сессии дедуплицируются при batch export по id.
- Полный `freehand web` и реальный SSE-поток в этих проверках не поднимались; используются mock HTTP и loopback `HttpServer`-заглушка в lifecycle-тестах. В тестах `HttpOverrides.global` временно отключается для loopback-запросов и восстанавливается в `finally`; на production не влияет.
- Ручное подключение сохраняет токен/URL до ping: при отказе или отмене они откатываются/очищаются, но аварийное завершение процесса между записями `SharedPreferences` и vault может оставить несогласованную пару; это не проверялось.
- Финальные проверки: `flutter analyze` без замечаний, `flutter test` — 246 тестов, `pytest runtime/tests` — 19, `pytest tools` — 7; coverage-гейт проходит (82.1% overall, 89.7% core, 94.0% data, 70.1% state; пороги 80/85/80/65).
