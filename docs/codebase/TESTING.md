# Testing Patterns

## Core Sections (Required)

### 1) Test Stack and Commands

- Primary test framework: Flutter test (`flutter_test`) for Dart/widget/screenshot tests; pytest for Python runtime/build tests.
- Assertion/mocking tools: `package:flutter_test` expectations, `package:http/testing.dart` `MockClient`, custom `http.BaseClient` for SSE streaming; pytest assertions and fixtures spawning real `freehand web`.
- Commands:

```bash
cd app && flutter pub get && flutter analyze --no-fatal-infos --no-fatal-warnings && flutter test
python3 -m pytest runtime/tests -q
```

### 2) Test Layout

- Test file placement pattern: Flutter tests in `app/test/`; Python tests in `runtime/tests/`.
- Naming convention: `*_test.dart`, `test_*.py` (functions `test_*`).
- Setup files and where they run: `app/test/screenshot_test.dart` loads bundled fonts in `setUpAll` and writes screenshots to `app/build/screenshots`; `runtime/tests/test_runtime.py` module fixture starts real `freehand web --json --no-open --port 0` with temp HOME and cleans up process group; CI installs pytest/rich/prompt_toolkit/anthropic for Python tests.

### 3) Test Scope Matrix

| Scope | Covered? | Typical target | Notes |
|-------|----------|----------------|-------|
| Unit | yes | `SseParser`, models parsing, formatting, `ChatTimeline`, image metadata, build script parsing/version pins/InRelease verification | Pure Dart/Python tests |
| Integration | yes | `FreehandClient` HTTP/SSE with MockClient; runtime Python HTTP API over real server (ping, state, sessions, events, terminal, search, login validation) | No external LLM calls |
| E2E / device | partial | Widget tests for welcome, composer, Markdown, activity, settings/data screens, provider/session/model/workbench sheets, onboarding/connect; screenshot rendering; no Android device/emulator E2E in CI | PRoot install/start/model selection must be checked on device per `AGENTS.md` |

### 4) Mocking and Isolation Strategy

- Main mocking approach: fake HTTP clients for Dart transport tests; fake `AppState`/`ChatController` with MockClient for widget/screenshot tests; Python runtime tests use a real subprocess with isolated temporary HOME and real loopback HTTP requests.
- Isolation guarantees: temp HOME per pytest module, process group terminated after module; screenshot tests set a fixed viewport (390x844) and deterministic fixtures; unit tests avoid network/native channels.
- Common failure mode in tests: Python runtime tests need `rich`/`prompt_toolkit` installed in subprocess environment; widget/screenshot tests require `fonts/MaterialIcons-Regular.otf` from Flutter test assets (`app/test/screenshot_test.dart`).

### 5) Coverage and Quality Signals

- Coverage tool + threshold: `flutter test --coverage` followed by `python3 tools/check_coverage.py app/coverage/lcov.info`; CI floors are 80% overall, 85% `lib/core`, 80% `lib/data` and 65% `lib/state`, ratcheted upward with new tests. The parser fails closed on missing/empty/duplicate records; gate tests live in `tools/test_check_coverage.py`.
- Current reported coverage: 82.2% overall (89.7% `lib/core`, 94.0% `lib/data`, 70.2% `lib/state`), 252 Flutter tests on 2026-12-16. Remaining large gaps are `chat_screen.dart` (33.8%), `settings_screen.dart` (68.5%), `app_state.dart` (62.0%), `home_shell.dart` (41.0%), `session_drawer.dart` (71.8%) and `message_view.dart` (68.0%).
- Known gaps/flaky areas: batch regression tests are source-string checks (`app/test/batch_regression_test.dart`) rather than behavioral tests and guard Kotlin no-follow runtime cleanup, release-workflow guards and the persistent notification Stop action; screen tests use shared fixtures/helpers from `app/test/support/screen_test_helpers.dart`, and several sheets need a taller test viewport (`useLargeScreen`). Connection/session lifecycle and chat-controller races are covered by `state_lifecycle_test.dart` / `chat_controller_test.dart`, while settings data screens, provider/model/session/workbench sheets, pickers and onboarding have widget tests. Device-only runtime install/start, microphone permission/`SpeechRecognizer`, TTS, notification toggles/Stop action, storage permissions and Keystore vault behavior are still not covered in CI. `runtime/tests/test_build_runtime.py` checks pinned versions, per-package SHA-256 hashes, the vendored Ubuntu keyring and signed `InRelease` package-hash parsing; `test_opencode_discovery.py`, `test_opencode_header.py` and `test_effort.py` cover the local provider and effort patches.

### 6) Evidence

- `.github/workflows/ci.yml`
- `app/test/api_client_test.dart`, `app/test/screenshot_test.dart`, `app/test/widget_test.dart`
- `app/test/settings_data_screens_test.dart`, `app/test/settings_extra_screens_test.dart`, `app/test/provider_sheet_test.dart`, `app/test/model_catalog_test.dart`, `app/test/session_sheet_test.dart`, `app/test/workbench_screens_test.dart`, `app/test/activity_screen_test.dart`, `app/test/onboarding_connect_test.dart`, `app/test/support/screen_test_helpers.dart`
- `runtime/tests/test_runtime.py`, `runtime/tests/test_build_runtime.py`, `runtime/tests/test_opencode_discovery.py`, `runtime/tests/test_opencode_header.py`, `runtime/tests/test_effort.py`, `tools/test_check_coverage.py`
- `docs/architecture.md`
