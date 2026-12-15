# Coding Conventions

## Core Sections (Required)

### 1) Naming Rules

| Item | Rule | Example | Evidence |
|------|------|---------|----------|
| Files | Dart/Python snake_case; Kotlin PascalCase | `app_state.dart`, `build_runtime.py`, `RuntimeInstaller.kt` | `app/lib/state/app_state.dart`, `runtime/build_runtime.py`, `app/android/.../RuntimeInstaller.kt` |
| Functions/methods | Dart/Python snake_case; Kotlin camelCase | `createSession`, `models_discovery_base`, `startBlocking` | `app/lib/data/api_client.dart`, `runtime/freehand/src/freehand/ui.py`, `RuntimeController.kt` |
| Types/interfaces | Dart/Kotlin PascalCase; Python classes PascalCase | `FreehandClient`, `RuntimeStatus`, `ApiError` | `app/lib/data/api_client.dart`, `app/lib/data/models.dart`, `runtime/freehand/src/freehand/server.py` |
| Constants/env vars | Dart/Kotlin/Python uppercase for env/shared constants; Dart private fields `_` | `FREEHAND_VERSION`, `PROOT_LOADER`, `_runtime` | `runtime/build_runtime.py`, `RuntimeController.kt`, `app/lib/state/app_state.dart` |

### 2) Formatting and Linting

- Formatter: none configured in repo (Dart analyzed by `flutter analyze`; Python follows upstream formatting).
- Linter: Flutter lints via `app/analysis_options.yaml`; Python tests via pytest; secret scan via gitleaks in CI.
- Most relevant enforced rules: `prefer_single_quotes`, `avoid_print`, `use_super_parameters`; deprecated member warnings ignored. `AGENTS.md` adds minimal-diff, `const`, early returns, comments explain why not what.
- Run commands: `cd app && flutter analyze --no-fatal-infos --no-fatal-warnings && flutter test`; `python3 -m pytest runtime/tests -q`.

### 3) Import and Module Conventions

- Import grouping/order: Dart standard/package/relative imports grouped by blank lines; Python standard/library/package imports; Kotlin standard Android/project imports.
- Alias vs relative import policy: relative imports inside `app/lib`; package imports in tests (`package:freehand_app/...`); Python package-qualified imports (`from freehand import ...`); no path aliases configured.
- Public exports/barrel policy: no barrel files; import concrete files (`../data/models.dart`, `../state/app_state.dart`).
- Localization convention: inline `tr(context, 'English', 'Русский')` helper instead of generated ARB files (`app/lib/core/i18n.dart`).
- Native secret convention: manual server tokens use `TokenVault` (Android Keystore AES-GCM) via `RuntimeBridge.saveToken/loadToken/clearToken`; never store new secrets in plaintext `SharedPreferences`.

### 4) Error and Logging Conventions

- Error strategy by layer: `FreehandClient` throws `ApiException(message, code, status, project)` on non-2xx/timeout; `AppState`/`ChatController` catch and store user-visible `error`; optional features swallow failures only with explicit comments; Kotlin uses `runCatching` and converts failures to `Phase.ERROR` with durable `last_error`.
- Logging style and required context fields: Kotlin `RuntimeController.log()` prefixes `[stdout]`/`[stderr]`/`[system]`, strips ANSI, keeps 600-line ring buffer and `runtime/freehand.log` (rotates at 2 MB); Python server/upstream uses its own structured logs/CLI output.
- Sensitive-data redaction rules: model keys live only in private app home; never commit keys/keystore/APK; CI gitleaks scans history; upstream hides proxy credentials in doctor output and uses safe error messages; Flutter shows only error text.

### 5) Testing Conventions

- Test file naming/location rule: Flutter `app/test/*_test.dart`; Python `runtime/tests/test_*.py`; screenshot tests render to `app/build/screenshots`.
- Mocking strategy norm: `package:http/testing.dart` `MockClient`/custom `BaseClient` for HTTP/SSE; model/timeline tests use plain data; widget tests use deterministic fake `AppState`; Python runtime tests launch real `freehand web` on temp HOME and call real HTTP endpoints; source-scan regression tests assert wiring in batch tests.
- Coverage expectation: CI runs analyze + all tests and enforces line floors via `tools/check_coverage.py` (80% overall, 85% `lib/core`, 80% `lib/data`, 65% `lib/state`). Raise the floors as tests are added; `AGENTS.md` requires RED test then minimal fix and no secrets in tests.

### 6) Evidence

- `app/analysis_options.yaml`
- `app/lib/core/i18n.dart`
- `AGENTS.md`
- `app/lib/data/api_client.dart`
- `app/test/api_client_test.dart`, `app/test/batch_regression_test.dart`
- `runtime/tests/test_runtime.py`
