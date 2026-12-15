# Codebase Structure

## Core Sections (Required)

### 1) Top-Level Map

| Path | Purpose | Evidence |
|------|---------|----------|
| `app/` | Flutter application (UI, state, HTTP client, Android shell, tests, fonts) | `app/pubspec.yaml`, `app/lib/main.dart`, `app/android/app/src/main/kotlin/...` |
| `runtime/` | Rootfs/PRoot/Freehand build script, vendored Freehand package, Python tests | `runtime/build_runtime.py`, `runtime/freehand/`, `runtime/tests/` |
| `docs/` | Architecture, dsh-go parity/spec, screenshots, generated code map | `docs/architecture.md`, `docs/dsh-go-parity.md`, `docs/codebase/` |
| `.github/workflows/` | CI, release, secret scan definitions | `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `.github/workflows/security-scan.yml` |
| `AGENTS.md` | Project-local agent rules and commands | `AGENTS.md` |
| `CHANGELOG.md`, `README.md`, `NOTICE.md`, `LICENSE` | Release notes, product docs, third-party notices, AGPL-3.0 license | `README.md`, `CHANGELOG.md`, `NOTICE.md`, `LICENSE` |

### 2) Entry Points

- Main Flutter runtime entry: `app/lib/main.dart` → `FreehandApp` (`app/lib/app.dart`) → `RootGate` (`HomeShell` or `OnboardingScreen`).
- Android host entry: `app/android/app/src/main/kotlin/io/github/cfyz1297/freehand/MainActivity.kt` exposes method/event channels to `RuntimeController`.
- Embedded Python engine entry: `RuntimeController.kt` runs `/opt/python/bin/python3 -c 'from freehand.cli import main; ...' web --json --no-open --port 0`; equivalent `runtime/build_runtime.py` writes `/opt/freehand/run.sh`.
- Build tool entry: `runtime/build_runtime.py:main()`; tests in `runtime/tests/` and `app/test/`.
- How entry is selected: Flutter `main()` builds `AppState`; root gate picks onboarding vs shell from runtime/connection state; Kotlin `RuntimeController` chooses among four PRoot launch modes (app-data/native × direct/linker).

### 3) Module Boundaries

| Boundary | What belongs here | What must not be here |
|----------|-------------------|------------------------|
| `app/lib/ui/` | Screens/widgets: onboarding, shell, chat, sessions, settings, workbench | HTTP transport, runtime process control |
| `app/lib/state/` | `AppState` (connections/settings/sessions), `ChatController` (one live session stream) | Platform channel/process implementation, JSON parsing helpers |
| `app/lib/data/` | `FreehandClient` HTTP/SSE, typed models, `ChatTimeline` reducer, `RuntimeBridge`, OpenCode catalog | UI widgets, direct Android native calls |
| `app/lib/core/` | Theme, motion, i18n, formatting, feedback, notifications, TTS bridge | Server protocol logic |
| `app/android/.../freehand/` | Runtime install/launch, foreground service, channels, TTS/speech bridges, Keystore vault | Agent logic or Flutter UI |
| `runtime/freehand/src/freehand/` | Vendored upstream Python Freehand (agent loop, providers, CLI, server, workbench, web UI) | Android/Flutter-specific UI logic; local changes recorded in `PATCHES.md` |
| `runtime/build_runtime.py` | Assemble rootfs/PRoot/Freehand assets deterministically | App UI behavior |

### 4) Naming and Organization Rules

- File naming pattern: Dart snake_case (`chat_controller.dart`, `home_shell.dart`), Python snake_case (`build_runtime.py`, `chat_timeline`), Kotlin PascalCase (`RuntimeController.kt`); tests `*_test.dart` and `test_*.py`.
- Directory organization pattern: layer-first in Flutter (`core`, `data`, `state`, `ui/<feature>`) and feature/domain folders inside `ui/`; vendored Python mirrors upstream layout (`runtime/`, `web/`, `integrations/`).
- Import conventions: relative imports inside `app/lib`; package imports (`package:freehand_app/...`) in tests; Python package imports (`from freehand import ...`) inside vendored package.
- Generated/artifact boundaries: `app/build/`, `runtime/.cache/`, `runtime/.work/`, `runtime/out/` are ignored; `docs/codebase/` is a snapshot map.

### 5) Evidence

- `app/lib/main.dart`
- `app/lib/app.dart`
- `app/lib/state/app_state.dart`
- `app/android/app/src/main/kotlin/io/github/cfyz1297/freehand/MainActivity.kt`
- `runtime/build_runtime.py`
- `.gitignore`
