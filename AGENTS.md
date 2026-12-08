# Freehand Android — AGENTS.md

Самодостаточное Android-приложение: Flutter-интерфейс + встроенный FreeHand (Ubuntu 24.04,
Python 3.12, PRoot), без ПК, root и Termux. APK собирается только через GitHub Actions и
публикуется в Releases. Текущее состояние и порядок релиза — `CHANGELOG.md`.

## Карта проекта

```
app/                 # Flutter: lib/ui (экраны), lib/state (AppState, чат), lib/data (API, модели)
app/android/         # Kotlin: RuntimeController, RuntimeInstaller, RuntimeService; targetSdk 28
runtime/             # сборка rootfs, PRoot, FreeHand; build_runtime.py
runtime/freehand/    # вендоренный FreeHand; локальные патчи — runtime/freehand/PATCHES.md
runtime/tests/       # Python-тесты движка
.github/workflows/   # ci.yml, release.yml, security-scan.yml
docs/                # архитектура и решения
```

## Команды

```bash
cd app
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test

python3 -m pytest runtime/tests        # движок
python3 runtime/build_runtime.py       # пересобрать rootfs/PRoot (долго)
```

Перед ответом «готово» прогонять analyze + `flutter test`; изменения runtime — ещё и
`python3 -m pytest runtime/tests`. Для проверки API движка поднимать локальный сервер
(`chroot /tmp/fhroot2 ... web --json --no-open --port 0`) и дергать настоящие ручки.

## Правила работы

- **Security gate**: перед тегом, релизом APK или передачей сборки наружу — проверить
  секреты в диффе/истории, права локального HTTP-API, обработку ключей, PRoot-команды и
  подпись. Подтверждённые high/critical блокируют выпуск. Сборка только для себя аудита
  не требует.
- Новая функция или багфикс — сначала падающий тест (RED), потом минимальный фикс
  (GREEN). Для UI — widget/screenshot-тест с детерминированными данными; если экран
  нельзя отрендерить, статический regression-тест по исходнику.
- Чистую логику выносить из виджетов; сеть и нативные вызовы не тянуть в тесты.
- **Не менять протокол в одностороннем порядке**: поле сессии/события/настройки должно
  быть проведено и в приложении, и в серверной части FreeHand; каждое поле — с тестом.
- **Fail-closed**: сеть, не-2xx, таймаут и неожиданный JSON — это ошибка, а не успех.
- **Секреты** никогда не попадают в код, тесты, логи и коммиты. Ключи моделей — только
  в приватной папке FreeHand; keystore, пароли и APK — только в GitHub Secrets/Releases.
- **PRoot**: не перезаписывать выполняющийся бинарник. Установку делать сравнением и
  атомарным rename; `targetSdk 28` и `--kill-on-exit` — осознанные решения.
- **Готовность модели** брать из `GET /api/state` (`ready`), не из `/api/settings`:
  у `/api/settings` поля `ready` нет.
- Стиль: `const`, ранние возвраты, минимальный диф; комментарий объясняет «почему», а не
  «что». Версия приложения — только в `app/pubspec.yaml`.
- **SemVer**: MAJOR — несовместимое изменение, MINOR — новая функциональность, PATCH —
  исправления. Ломающее изменение не выпускать под patch-номером.
- Релиз: тег `vX.Y.Z` → GitHub Release с `freehand-android-X.Y.Z-arm64.apk` и
  `.sha256`; текст релиза сначала по-английски, затем по-русски. APK не коммитить.
- **Проверять на устройстве то, что нельзя проверить в CI**: первый запуск, установку
  ключа, выбор модели, уведомления. Если устройства нет — честно писать, что не проверено.

## Git и CI

- `gh` авторизован как `cfyz1297`, scopes `repo, workflow, gist, read:org`. Пуш в
  `.github/workflows/*` требует scope `workflow`.
- Активные workflow: `ci`, `release`, `Security scan`. Секреты подписи:
  `FREEHAND_KEYSTORE_*`.
- Релиз собирает runtime и APK, проверяет нативные библиотеки и подпись; артефакты
  (`*.apk`, `*.aab`, keystore) в Git не попадают.
- Ветка `main`; после проверки CI — пуш и тег только с зелёным CI.
