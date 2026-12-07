# Freehand for Android

> **Freehand. Give the model a freehand — on your phone.**
>
> Настоящий Python-Freehand, целиком на телефоне. Без ПК, без Termux и без root.

**Freehand for Android** — самодостаточное Android-приложение, которое запускает оригинальный
[Microsoft Freehand](https://github.com/microsoft/FreeHand) в собственной среде Ubuntu (PRoot),
а общается с ним через нативный интерфейс на Flutter. Агент, bash, git, Python и все сессии живут
внутри APK: телефону нужен только интернет и ключ провайдера.

[![build](https://github.com/cfyz1297/freehand-android/actions/workflows/ci.yml/badge.svg)](https://github.com/cfyz1297/freehand-android/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/cfyz1297/freehand-android?display_name=tag&include_prereleases)](https://github.com/cfyz1297/freehand-android/releases)

## Что внутри

| Слой | Что это |
|---|---|
| Интерфейс | Flutter, нативная тёмная и светлая тема, анимации, Markdown и подсветка кода |
| Агент | Оригинальный `freehand` 0.1.3 (Python), без переписывания логики |
| Среда | Ubuntu 24.04 + Python 3.12 + bash + git в PRoot, без root |
| Связь | Локальный HTTP/SSE API Freehand, токен только в памяти |
| Данные | Сессии, настройки и ключи — в приватной папке приложения |

## Скачать

APK собирается в GitHub Actions и лежит в [Releases](https://github.com/cfyz1297/freehand-android/releases/latest).
Нужен Android 8.0+ и ARM64.

## Сборка

```bash
# один раз: собрать rootfs для ARM64 (Linux x86_64 или ARM64, ~3 ГБ)
python3 runtime/build_runtime.py

# APK
cd app && flutter pub get && flutter build apk --release --target-platform android-arm64
```

CI делает то же самое и прикладывает APK к релизу.

## Тесты

```bash
cd app && flutter analyze && flutter test
python3 -m pytest runtime/tests -q
```

## Лицензии

Код приложения — AGPL-3.0-or-later. Freehand — MIT (Microsoft). PRoot — GPL-2.0.
Сторонние компоненты перечислены в [NOTICE.md](NOTICE.md) и в разделе «О приложении».
