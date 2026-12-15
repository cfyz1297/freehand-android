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
| Unit | yes | `SseParser`, models parsing, formatting, `ChatTimeline`, build script parsing/version pins | Pure Dart/Python tests |
| Integration | yes | `FreehandClient` HTTP/SSE with MockClient; runtime Python HTTP API over real server (ping, state, sessions, events, terminal, search, login validation) | No external LLM calls |
| E2E / device | partial | Widget tests (welcome, composer, Markdown, activity, send/stop); screenshot rendering; no Android device/emulator E2E in CI | PRoot install/start/model selection must be checked on device per `AGENTS.md` |

### 4) Mocking and Isolation Strategy

- Main mocking approach: fake HTTP clients for Dart transport tests; fake `AppState`/`ChatController` with MockClient for widget/screenshot tests; Python runtime tests use a real subprocess with isolated temporary HOME and real loopback HTTP requests.
- Isolation guarantees: temp HOME per pytest module, process group terminated after module; screenshot tests set a fixed viewport (390x844) and deterministic fixtures; unit tests avoid network/native channels.
- Common failure mode in tests: Python runtime tests need `rich`/`prompt_toolkit` installed in subprocess environment; widget/screenshot tests require `fonts/MaterialIcons-Regular.otf` from Flutter test assets (`app/test/screenshot_test.dart`).

### 5) Coverage and Quality Signals

- Coverage tool + threshold: none configured (`[TODO]` no coverage target in repo).
- Current reported coverage: `[TODO]` not measured/reported.
- Known gaps/flaky areas: batch regression tests are source-string checks (`app/test/batch_regression_test.dart`) rather than behavioral tests; screenshot tests render UI but don't pixel-compare baselines; device-only runtime install/start, microphone permission/`SpeechRecognizer`, TTS, notification toggles and Keystore vault behavior are not covered in CI; local OpenCode Go provider header patch lacks dedicated Python test. `runtime/tests/test_build_runtime.py` checks pinned versions and per-package SHA-256 hashes.

### 6) Evidence

- `.github/workflows/ci.yml`
- `app/test/api_client_test.dart`, `app/test/screenshot_test.dart`, `app/test/widget_test.dart`
- `runtime/tests/test_runtime.py`, `runtime/tests/test_build_runtime.py`, `runtime/tests/test_opencode_discovery.py`
- `docs/architecture.md`
