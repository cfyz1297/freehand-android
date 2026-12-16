# Architecture

## Core Sections (Required)

### 1) Architectural Style

- Primary style: layered mobile frontend around an embedded local HTTP/SSE backend; native Android host manages the embedded Linux runtime.
- Why this classification: `app/lib/ui` depends on `app/lib/state`, which calls `app/lib/data/api_client.dart`; the real agent logic lives in vendored Python under `runtime/freehand` and is started as a PRoot child process by Kotlin (`RuntimeController.kt`).
- Primary constraints: no agent loop reimplementation in Dart; APK sideloaded with `targetSdk 28` so PRoot can execute; app-private home is bind-mounted over `/root` and survives rootfs updates; loopback HTTP API requires startup token.

### 2) System Flow

```text
Flutter main/AppState
  -> RuntimeBridge (Method/EventChannel)
  -> RuntimeController starts Termux PRoot + Ubuntu rootfs
  -> /opt/python/bin/python3 -m freehand ... web --json --no-open --port 0
  -> stdout JSON {url, version} -> token parsed -> EventChannel status=running
  -> AppState creates FreehandClient(baseUrl, token) -> GET /api/ping, /api/state, /api/settings, /api/models
  -> ChatController opens GET /api/sessions/{id}/events (SSE with Bearer header)
  -> ChatTimeline reducer updates UI; POST endpoints drive messages/workbench/settings
```

1. `RuntimeInstaller` unpacks `assets/runtime/rootfs-arm64.tar.xz` into app-private `files/runtime/rootfs` and patches/installs PRoot binaries by atomic rename.
2. `RuntimeController` starts the foreground service and PRoot with bind mount `files/freehand/home:/root`, `--kill-on-exit`, and a launch-mode fallback loop across retries.
3. The Python process announces a loopback URL with token; Kotlin splits `url`/`token`, publishes `RuntimeStatus` over the event channel, and streams logs.
4. Flutter `AppState._connect` validates with `/api/ping`, loads overview/settings/models, and `FreehandClient` adds `Authorization: Bearer <token>` to every API/SSE/media request.
5. `ChatController` subscribes to session SSE, reconnects with exponential backoff after failures, and feeds events into `ChatTimeline` for rendering.
6. Workbench/settings/session actions call typed `FreehandClient` methods that mirror upstream `/api/*` routes.

### 3) Layer/Module Responsibilities

| Layer or module | Owns | Must not own | Evidence |
|-----------------|------|--------------|----------|
| `app/lib/ui` | Screens, widgets, layout, dialogs, workbench panels | HTTP/SSE protocol, process spawning | `app/lib/ui/**`, `app/lib/app.dart` |
| `app/lib/state` | App lifecycle state, connection/client selection, chat controllers/reconnect | Native runtime implementation, raw JSON parsing | `app/lib/state/app_state.dart`, `app/lib/state/chat_controller.dart` |
| `app/lib/data` | HTTP/SSE client, typed models, timeline event reducer, runtime bridge/catalog | Widget layout, process installation | `app/lib/data/api_client.dart`, `chat_timeline.dart`, `runtime.dart`, `models.dart` |
| `app/android/.../freehand` | Runtime unpack/start/stop/logs, PRoot launch modes, foreground service, TTS/speech, Keystore token vault | Agent behavior, session persistence | `RuntimeController.kt`, `RuntimeInstaller.kt`, `RuntimeService.kt`, `VoiceBridge.kt`, `SpeechBridge.kt`, `TokenVault.kt` |
| `runtime/freehand` | Upstream FreeHand agent, providers, sessions, HTTP API, workbench, web UI | Flutter app concerns; local changes listed in `PATCHES.md` | `runtime/freehand/PATCHES.md`, `runtime/freehand/src/freehand/` |
| `runtime/build_runtime.py` | Download/extract pinned Ubuntu/CPython/PRoot, install wheels, build deterministic rootfs/manifest | Runtime launch at app time | `runtime/build_runtime.py` |

### 4) Reused Patterns

| Pattern | Where found | Why it exists |
|---------|-------------|---------------|
| `ChangeNotifier` + `provider` | `AppState`, `ChatController`, `app.dart` | Single shared app state and per-session notifier for Flutter widgets |
| Adapter/client | `FreehandClient` (`app/lib/data/api_client.dart`) | Isolates all `/api/*` transport, auth headers, JSON decoding, errors |
| Event reducer | `ChatTimeline.apply` (`app/lib/data/chat_timeline.dart`) | Deterministic mapping of SSE/history events into typed timeline entries |
| Platform channels | `MainActivity.kt`, `RuntimeBridge` (`app/lib/data/runtime.dart`) | Bridge Flutter to Kotlin runtime lifecycle and Android TTS |
| Vendored upstream with patch ledger | `runtime/freehand/UPSTREAM`, `PATCHES.md` | Keeps original FreeHand logic while documenting local OpenCode Go, effort and notification-related changes |
| Fail-closed decoding | `FreehandClient._decode`, model parsers in `models.dart`, `ChatController` error paths | Non-2xx/timeout/unexpected JSON surface as `ApiException`/errors instead of success |

### 5) Known Architectural Risks

- Vendored upstream and local patches can drift on sync; only `runtime/freehand/PATCHES.md` documents local differences, and tests cover OpenCode discovery/header and effort behavior.
- Large UI files (`chat_screen.dart`, `provider_sheet.dart`, `message_view.dart`) mix presentation and action wiring; regressions are guarded partly by source-scan tests.
- Android runtime startup has four launch-mode fallbacks and process/cache state; failures depend on device ROM behavior and cannot be fully verified in CI without an emulator/device.
- Manual remote connections store URL/token in `SharedPreferences` and use cleartext-capable HTTP client (`usesCleartextTraffic=true`), so a user-supplied `http://` remote endpoint is not confidential.

### 6) Evidence

- `docs/architecture.md`
- `app/lib/main.dart`, `app/lib/app.dart`
- `app/lib/state/app_state.dart`, `app/lib/state/chat_controller.dart`
- `app/lib/data/api_client.dart`, `app/lib/data/chat_timeline.dart`
- `app/android/app/src/main/kotlin/io/github/cfyz1297/freehand/RuntimeController.kt`
- `runtime/freehand/UPSTREAM`, `runtime/freehand/PATCHES.md`
- `runtime/build_runtime.py`
