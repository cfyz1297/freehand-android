# Technology Stack

## Core Sections (Required)

### 1) Runtime Summary

| Area | Value | Evidence |
|------|-------|----------|
| Primary language | Dart/Flutter UI + Python agent runtime + Kotlin Android shell | `app/pubspec.yaml`, `runtime/freehand/src/freehand/__init__.py`, `app/android/app/src/main/kotlin/io/github/cfyz1297/freehand/MainActivity.kt` |
| Runtime + version | Flutter SDK `^3.10.0` (CI: Flutter 3.50.2), CPython `3.12.15` embedded in Ubuntu 24.04.5 arm64, minSdk 26 / targetSdk 28 | `app/pubspec.yaml`, `.github/workflows/ci.yml`, `runtime/build_runtime.py`, `app/android/app/build.gradle.kts` |
| Package manager | Flutter `pub` (`pubspec.yaml` + tracked `pubspec.lock`, enforced in CI/release), pinned `pip` requirements inside guest | `app/pubspec.yaml`, `app/pubspec.lock`, `.github/workflows/ci.yml`, `runtime/freehand/requirements.txt`, `runtime/build_runtime.py` |
| Module/build system | Flutter + Gradle Kotlin DSL (AGP/Flutter plugin) for APK; Python script `runtime/build_runtime.py` builds rootfs assets | `app/android/app/build.gradle.kts`, `app/android/settings.gradle.kts`, `runtime/build_runtime.py` |

### 2) Production Frameworks and Dependencies

| Dependency | Version | Role in system | Evidence |
|------------|---------|----------------|----------|
| `freehand` (vendored upstream) | `0.1.5`, commit `a5e3ebe` (local patches in `PATCHES.md`) | Real Python agent, HTTP/SSE server, web UI | `runtime/freehand/UPSTREAM`, `runtime/freehand/PATCHES.md` |
| Flutter | SDK ^3.10.0 | Mobile UI framework | `app/pubspec.yaml` |
| `provider` | `^6.1.2` | AppState/ChatController injection | `app/pubspec.yaml`, `app/lib/main.dart` |
| `http` | `^1.2.0` | HTTP + SSE transport to local Freehand API | `app/lib/data/api_client.dart` |
| `shared_preferences` | `^2.3.0` | Theme, language, manual connection settings | `app/lib/state/app_state.dart` |
| `flutter_local_notifications` | `^23.0.4` | Background turn/error notifications | `app/lib/core/notifications.dart` |
| `xterm`, `pdfrx`, `flutter_markdown_plus`, `flutter_math_fork`, `markdown`, `image_picker`, `archive`, `file_picker`, `share_plus`, `url_launcher`, `package_info_plus`, `intl`, `collection` | versions in pubspec / `pubspec.lock` | Terminal, PDF/HTML previews, Markdown + LaTeX math, image capture, ZIP export, pickers, sharing, formatting | `app/pubspec.yaml`, `app/pubspec.lock` |
| `rich`, `prompt_toolkit`, `anthropic`, `Pillow`, `httpx2`, `pydantic`, etc. | pinned exact versions in `requirements.txt` | Python runtime dependencies for TUI/web/Anthropic provider and image resizing | `runtime/freehand/requirements.txt` |
| `org.apache.commons:commons-compress`, `org.tukaani:xz` | `1.27.1`, `1.10` | Verify/unpack rootfs `.tar.xz` on Android | `app/android/app/build.gradle.kts`, `app/android/app/src/main/kotlin/io/github/cfyz1297/freehand/RuntimeInstaller.kt` |
| Android Keystore AES-GCM, `SpeechRecognizer`, `TextToSpeech` | platform APIs | Encrypted manual token, voice input, read aloud | `app/android/app/src/main/kotlin/io/github/cfyz1297/freehand/TokenVault.kt`, `SpeechBridge.kt`, `VoiceBridge.kt` |
| Ubuntu Base + Termux PRoot | Ubuntu 24.04.5 arm64, PRoot 5.1.107.104 | Linux userland and proot execution without root | `runtime/build_runtime.py` |

### 3) Development Toolchain

| Tool | Purpose | Evidence |
|------|---------|----------|
| `flutter analyze --no-fatal-infos --no-fatal-warnings` | Static analysis | `.github/workflows/ci.yml`, `app/analysis_options.yaml` |
| `flutter test` | Unit/widget/screenshot tests | `.github/workflows/ci.yml`, `app/test/*.dart` |
| `flutter test --coverage` + `python3 tools/check_coverage.py app/coverage/lcov.info` | Line-coverage floors (80% overall, 85% core, 80% data, 65% state) | `.github/workflows/ci.yml`, `tools/check_coverage.py` |
| `pytest` | Python runtime/build tests | `.github/workflows/ci.yml`, `runtime/tests/*.py` |
| GitHub Actions | `ci`, `release`, `security-scan` (gitleaks) | `.github/workflows/*.yml` |
| `runtime/build_runtime.py` | Build `rootfs-arm64.tar.xz`, `manifest.json`, `jniLibs` | `runtime/build_runtime.py` |

### 4) Key Commands

```bash
cd app
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test

python3 -m pytest runtime/tests -q
python3 runtime/build_runtime.py
python3 runtime/build_runtime.py --force
```

### 5) Environment and Config

- Config sources: `app/pubspec.yaml`, `runtime/freehand/UPSTREAM`, `runtime/freehand/requirements.txt`, `runtime/ubuntu-noble-arm64.json`, `.github/workflows/*.yml`.
- Required CI secrets: `FREEHAND_KEYSTORE_BASE64`, `FREEHAND_KEYSTORE_PASSWORD`, `FREEHAND_KEY_ALIAS`, `FREEHAND_KEY_PASSWORD` (release signing; debug key fallback locally).
- Environment variables at runtime: `HOME=/root`, `PYTHONPATH=/opt/freehand:/opt/freehand/deps`, `PROOT_LOADER`, `PROOT_TMP_DIR`, `LD_LIBRARY_PATH`, `PROOT_NO_SECCOMP`; optional phone storage bind `/storage/emulated/0:/sdcard`.
- Deployment constraints: sideloaded APK, `targetSdk 28` and `--kill-on-exit` are deliberate for PRoot; app is ARM64 (`arm64-v8a`) only.

### 6) Evidence

- `app/pubspec.yaml`
- `runtime/freehand/UPSTREAM`
- `runtime/freehand/requirements.txt`
- `runtime/build_runtime.py`
- `app/android/app/build.gradle.kts`
- `.github/workflows/ci.yml`
