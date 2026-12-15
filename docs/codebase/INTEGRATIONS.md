# External Integrations

## Core Sections (Required)

### 1) Integration Inventory

| System | Type (API/DB/Queue/etc) | Purpose | Auth model | Criticality | Evidence |
|--------|---------------------------|---------|------------|-------------|----------|
| Embedded Freehand HTTP/SSE API (`127.0.0.1:<random>`) | Local HTTP + SSE | All sessions, settings, messages, workbench, files, events | Token generated at startup; `Authorization: Bearer <token>` header (upstream 0.1.4+ also uses path-scoped tickets for browser-loaded URLs) | high | `app/lib/data/api_client.dart`, `RuntimeController.kt`, `runtime/freehand/src/freehand/server.py` |
| Model provider APIs (OpenAI, Anthropic, OpenRouter, Gemini, DeepSeek, Kimi, OpenCode Go/Console, Ollama, LM Studio, custom OpenAI-compatible) | HTTPS/HTTP (user-configured) | LLM chat/streaming/tool calls | Provider API keys or subscription sign-in stored in private `/root/.freehand` (`auth.json`/config) by upstream | high | `app/lib/ui/chat/provider_sheet.dart`, `app/lib/ui/settings/connections_screen.dart`, `runtime/freehand/src/freehand/runtime/providers.py`, `runtime/freehand/src/freehand/runtime/auth.py` |
| GitHub Copilot / ChatGPT subscription auth | OAuth/device flow via upstream | Optional subscription sign-in | Device/OAuth tokens in upstream auth store | med | `runtime/freehand/src/freehand/runtime/auth.py`, `runtime/freehand/src/freehand/runtime/copilot.py` |
| OpenCode Go/Console catalog & chat | HTTPS | Model discovery + chat | API key + local `x-opencode-session` header patch | med | `runtime/freehand/src/freehand/ui.py`, `runtime/freehand/src/freehand/runtime/providers.py`, `app/lib/data/opencode_models.dart` |
| MCP servers | stdio/HTTP (user-configured) | External tools | Server-specific config under `.freehand` | med | `runtime/freehand/src/freehand/mcp.py`, `app/lib/ui/settings/mcp_screen.dart`, `app/lib/data/api_client.dart` |
| Android TextToSpeech + SpeechRecognizer | Platform `MethodChannel` | Read-aloud replies and composer voice input (microphone permission on first use) | Local device API | low | `app/android/.../VoiceBridge.kt`, `SpeechBridge.kt`, `app/lib/core/voice.dart`, `AndroidManifest.xml` |
| Android Keystore (`TokenVault`) | Platform API / encrypted SharedPreferences | Encrypt manual remote server token with AES-256-GCM; legacy plaintext migrates once | Android Keystore key alias `freehand_manual_token` | high | `app/android/.../TokenVault.kt`, `app/lib/data/runtime.dart`, `app/lib/state/app_state.dart` |
| GitHub releases/CI build sources (Ubuntu Base, python-build-standalone, Termux packages, PyPI wheels) | HTTPS downloads during runtime build | Assemble embedded rootfs | Public sources with pinned SHA for base/PRoot/Python; pinned pip versions | high (build-time) | `runtime/build_runtime.py`, `runtime/freehand/requirements.txt` |

### 2) Data Stores

| Store | Role | Access layer | Key risk | Evidence |
|-------|------|--------------|----------|----------|
| `files/freehand/home` bind-mounted as `/root` | Persistent conversations, projects, `.freehand` config/keys, shell/git config | Guest Freehand + `RuntimeInstaller.prepareHome` | App-private but `usesCleartextTraffic=true`, backup disabled; manual token also in SharedPreferences | `RuntimeInstaller.kt`, `RuntimeController.kt`, `AndroidManifest.xml`, `app/lib/state/app_state.dart` |
| `files/runtime/rootfs` + `installed.json` | Unpacked Ubuntu rootfs and manifest hash marker | `RuntimeInstaller.kt` | Reinstallation on manifest change; disk space check | `RuntimeInstaller.kt` |
| `SharedPreferences` | Theme/accent/language/chat scale/haptics/sounds, Enter-to-send, notification toggles, manual URL, launch mode, install flags; manual token is in `freehand_secure` via Keystore vault | `AppState`, `RuntimeController`, `TokenVault` | Non-secret prefs plaintext (app-private sandbox); token encrypted with Android Keystore | `app/lib/state/app_state.dart`, `RuntimeController.kt`, `TokenVault.kt` |
| `cacheDir/proot-tmp` | PRoot temp dir | `RuntimeController.kt` | Cleanup not explicit on exit | `RuntimeController.kt` |

### 3) Secrets and Credentials Handling

- Credential sources: provider keys entered via Settings/Connections login flow into upstream private Freehand home; CI signing secrets in GitHub Secrets; `FREEHAND_KEYSTORE_*` only consumed during Gradle release build; manual remote connection token in `SharedPreferences`.
- Hardcoding checks: no secrets found in tracked files inspected; CI `gitleaks` scans full history on push/PR; keystore/APK ignored in `.gitignore`.
- Rotation/lifecycle: local HTTP token generated per engine start (`secrets.token_urlsafe(24)` upstream), not persisted; model keys managed by upstream; keystore injected per CI build.

### 4) Reliability and Failure Behavior

- Retry/backoff behavior: `ChatController` reconnects SSE with exponential backoff (400 ms doubling to 12 s) and refreshes session state; runtime start retries across four launch modes on next attempt; upstream providers have their own retry/stream stall timeouts in 0.1.5.
- Timeout policy: `FreehandClient` uses 30 s GET, 60 s POST/bytes; upstream server request timeouts; Kotlin waits up to 60 s for engine startup JSON.
- Circuit-breaker or fallback behavior: `RootGate` shows retry/disconnected screen with engine log; `AppState` tries a second start after 1 s if first reports installed but not running; release build falls back to debug signing if CI secrets absent.

### 5) Observability for Integrations

- Logging around external calls: engine stdout/stderr captured by `RuntimeController` and persisted to `runtime/freehand.log`; Flutter surfaces API errors in state/UI; upstream logs session/provider errors.
- Metrics/tracing coverage: no APM/metrics/tracing; only CI artifacts/screenshots and runtime logs.
- Missing visibility gaps: no structured client telemetry, no log rotation UI beyond file size cap, device-specific PRoot launch failures only visible in engine log.

### 6) Evidence

- `app/lib/data/api_client.dart`
- `runtime/freehand/src/freehand/server.py`
- `runtime/freehand/src/freehand/runtime/providers.py`
- `runtime/freehand/src/freehand/runtime/auth.py`
- `app/android/app/src/main/kotlin/io/github/cfyz1297/freehand/RuntimeController.kt`
- `app/lib/state/app_state.dart`
- `.github/workflows/security-scan.yml`, `.github/workflows/release.yml`
