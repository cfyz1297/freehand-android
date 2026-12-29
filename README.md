# Freehand for Android

> **Give the model a freehand — on your phone.**
>
> Настоящий Python-Freehand целиком на телефоне: без ПК, Termux и root.

**Freehand for Android** — самодостаточное Android-приложение: оригинальный
[Microsoft Freehand](https://github.com/microsoft/FreeHand) работает внутри собственной
Ubuntu 24.04 (PRoot), а нативный интерфейс на Flutter общается с ним через локальный
HTTP/SSE API. Агент, bash, git, Python и все разговоры живут внутри APK — телефону нужны
только интернет и ключ модели.

[![ci](https://github.com/cfyz1297/freehand-android/actions/workflows/ci.yml/badge.svg)](https://github.com/cfyz1297/freehand-android/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/cfyz1297/freehand-android?display_name=tag&include_prereleases)](https://github.com/cfyz1297/freehand-android/releases)

| | |
|---|---|
| ![Первый запуск](docs/screenshots/onboarding.png) | ![Новый разговор](docs/screenshots/welcome.png) |
| ![Разговор](docs/screenshots/chat.png) | ![Настройки](docs/screenshots/settings.png) |

## Что внутри

| Слой | Что это |
|---|---|
| Интерфейс | Flutter, светлая и тёмная тема, шрифты Fraunces/Manrope/JetBrains Mono, анимации, Markdown |
| Агент | Оригинальный `freehand` 0.2.1 (Python), без переписывания логики |
| Среда | Ubuntu 24.04 + CPython 3.12 + bash + git + PRoot, без root |
| Связь | Локальный API Freehand на 127.0.0.1, токен создаётся при запуске |
| Данные | Сессии, настройки, ключи и проекты — в приватной папке приложения |

### Возможности

- Разговоры с потоковым ответом, мыслями модели, карточками bash-команд и diff-ами.
- Уточняющие вопросы модели: варианты ответа или свой текст прямо над полем ввода.
- Вложения-изображения (до 8 файлов, 4 МБ каждый), голосовой ввод с системным распознаванием и чтение ответов вслух.
- Уведомления о завершении и ошибках хода можно включать по отдельности; на аппаратной клавиатуре доступна настройка отправки по Enter.
- Проекты и «No project», закрепление, архив, поиск по названиям и содержимому.
- Переименование, ветвление, rewind, undo, просмотр контекста модели, экспорт в Markdown и HTML.
- Выбор модели и reasoning effort, ключи OpenAI / Anthropic / OpenRouter / Gemini / DeepSeek / Kimi,
  **OpenCode Go / Console**, любой OpenAI-совместимый шлюз, Ollama и LM Studio; вход через ChatGPT или GitHub Copilot.
- Workbench: файлы, картинки, PDF и HTML прямо в приложении (HTML — ещё и в браузере),
  отправка файлов, изменения, git (ветки, worktrees, diff, stage, коммит,
  fetch/pull/push, stash), интерактивный терминал и запуск сохранённых скриптов проекта.
- Skills и MCP-серверы, настройки темы, акцента, размера текста, звуков/тактильности, рассуждений и поиска по настройкам.
- Usage: расход, токены и модель по каждой сессии; лимиты тарифов, которые отдаёт провайдер.
- Уведомления в фоне с отдельными переключателями для завершённых ходов и ошибок; интерфейс на русском или английском (выбор в настройках).
- Workspaces: временные worktree и очистка места.
- Trash: удалённые разговоры можно восстановить или стереть навсегда.
- MCP-серверы показывают свои инструменты; Skills читаются из `~/.freehand/skills`.
- Логи движка, перезапуск и остановка Linux-среды, файлы телефона в `/sdcard`.
- Подключение к удалённому Freehand-серверу по URL и токену; токен хранится зашифрованным в Android Keystore.
- Всё работает офлайн после установки; сеть нужна только для вызова модели.

## Скачать

APK собирается в GitHub Actions и публикуется в [Releases](https://github.com/cfyz1297/freehand-android/releases/latest).
Нужен Android 8.0+ и ARM64 (`arm64-v8a`).

Первый запуск распаковывает Linux-среду (около 1 ГБ на диске, 1–2 минуты). Дальше приложение
открывается сразу.

### Ключ модели

Откройте настройки (шестерёнка) → **Models & keys** → выберите провайдера и вставьте ключ.
Для ChatGPT/Copilot приложение откроет браузер и дождётся входа. Ключи сохраняются внутри
приватной папки Freehand на телефоне и не отправляются никуда, кроме выбранного API.

## Сборка

```bash
# один раз: собрать rootfs (Linux x86_64 или ARM64, ~3 ГБ, 10–20 минут)
python3 runtime/build_runtime.py

# APK
cd app
flutter pub get
flutter build apk --release --target-platform android-arm64
```

GitHub Actions делает то же самое: `.github/workflows/ci.yml` собирает runtime, гоняет
Dart/Python-тесты, рендерит скриншоты и прикладывает APK к запуску. Тег `v*` запускает
`.github/workflows/release.yml` и публикует подписанный APK.

Подпись: постоянный ключ хранится в GitHub Actions secrets (`FREEHAND_KEYSTORE_*`).
Без секретов fork соберёт APK с debug-подписью.

## Тесты

```bash
cd app
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test

python3 -m pytest runtime/tests -q
```

- Dart: SSE-парсер, модели, формат, reducer разговора, API-клиент, виджеты и скриншоты.
- Python: настоящий `freehand web` из вендоренной копии, API, SSE и терминал.
- Скриншоты из CI лежат в артефакте `ui-screenshots`.

## Архитектура

```text
Flutter UI  ──HTTP/SSE──▶  127.0.0.1:<port> Freehand (Python)
    │                         │
    │ MethodChannel           ├─ /opt/python 3.12
    ▼                         ├─ /opt/freehand + wheels
RuntimeController (Kotlin)    ├─ /root/workspace (проекты)
    │                         └─ bash / git / PTY
    └── PRoot ──▶ Ubuntu 24.04 rootfs (assets)
```

Подробнее — [docs/architecture.md](docs/architecture.md).

## Безопасность и ограничения

- Freehand **не имеет песочницы**: модель выполняет команды с правами приложения. Не давайте
  агенту незнакомые репозитории и не подключайте чужие MCP-серверы без понимания.
- `targetSdk 28` выбран намеренно: только так Termux PRoot и гостевые бинарники могут
  запускаться из памяти приложения на современных Android. Приложение ставится вручную,
  не через Google Play.
- `/sdcard` включается отдельно и зависит от разрешений Android на конкретной прошивке.
- iOS, x86-эмулятор и 32-битные устройства пока не поддерживаются.

## Лицензии

Код приложения — AGPL-3.0-or-later. Freehand — MIT (Microsoft). PRoot — GPL-2.0.
Сторонние компоненты перечислены в [NOTICE.md](NOTICE.md).
