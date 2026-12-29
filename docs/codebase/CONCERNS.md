# Codebase Concerns

## Core Sections (Required)

### 1) Top Risks (Prioritized)

| Severity | Concern | Evidence | Impact | Suggested action |
|----------|---------|----------|--------|------------------|
| high | Local upstream patches (`providers.py`, `ui.py`, `control.py`, `session.py`, `suggestions.py`) must be manually reapplied on every FreeHand sync; `PATCHES.md` documents them | `runtime/freehand/PATCHES.md`, `runtime/freehand/UPSTREAM` | Upstream updates can silently lose OpenCode Go routing/model discovery and effort consistency fixes | Keep patch tests (`test_opencode_*`, `test_effort`) and reapply from diff during sync |
| med | Device-only PRoot/runtime startup paths cannot be verified in CI; four launch-mode fallback matrix | `RuntimeController.kt`, `AGENTS.md` “Проверять на устройстве” | Startup failures may only appear on specific Android ROMs | Test install/start/model/notifications on device before release; log fallback mode |
| low | Remote URL/TLS policy is enforced in Dart, not at every Android HTTP stack; no certificate pinning | `app/lib/core/server_url.dart`, `app/lib/core/url_utils.dart`, `AndroidManifest.xml`, `res/xml/network_security_config.xml` | Loopback cleartext is required for the embedded server; remote hosts use HTTPS and are checked before saving/connecting | Keep URL validation at every call site; verify cleartext behavior on device; consider pinning only if a fixed remote host becomes supported |
| low | Dart line coverage is 82.2% overall (89.7% `lib/core`, 94.0% `lib/data`, 70.2% `lib/state`); UI tests now cover most settings/data/provider/workbench sheets, but `chat_screen.dart` (33.8%), `home_shell.dart` (41.0%), `app_state.dart` (62.0%) and several long screens still have lower coverage, and no device tests run | `app/test/`, `tools/check_coverage.py`, `.github/workflows/ci.yml` | CI fails below 80% overall / 85% core / 80% data / 65% state, but regressions in untested UI paths can still pass | Raise the ratchet incrementally and add device/emulator smoke tests for native bridges |
| low | Large monolithic UI/provider files with high churn (`chat_screen.dart`, `provider_sheet.dart`, `settings_screen.dart`) | `wc -l`, git recent commits | Harder to review and regression-test; source-scan tests are brittle | Split only when changing those screens; add focused widget tests |
| low | New voice input/permission and Keystore vault paths are Android-device-only; no CI device tests | `SpeechBridge.kt`, `TokenVault.kt`, `app/android/app/src/main/AndroidManifest.xml` | Runtime permission flow, speech service availability or Keystore key invalidation can fail on a specific ROM unseen by CI | Test microphone permission, speech recognition and remote token persistence on a device before release |

### 2) Technical Debt

| Debt item | Why it exists | Where | Risk if ignored | Suggested fix |
|-----------|---------------|-------|-----------------|---------------|
| Source-string regression tests | Fast guard for wiring after batch changes | `app/test/batch_regression_test.dart` | Tests can pass while behavior breaks, or fail on harmless renames | Replace with behavior/widget tests as screens are touched |
| Duplicated model test fixture (`models_test.dart` / `screenshot_test.dart`) | Hard-coded fake API version fixtures | `app/test/models_test.dart`, `app/test/screenshot_test.dart` | Stale fake version values (`0.1.3`) drift from engine `0.1.5` | Update fixtures or centralize fake data `[TODO]` |
| Generated code map snapshot | Documentation snapshot by skill workflow | `docs/codebase/`, `docs/codebase/.map-head` | Map becomes stale after code changes; check `.map-head` before trusting | Re-run `acquire-codebase-knowledge` when stale |
| Runtime package manifest default fallback hard-coded | Kotlin fallback if manifest field missing | `RuntimeInstaller.kt` (`freehand = json.optString("freehand", "0.2.1")`) | Another version constant to keep in sync | Keep in sync or fail if manifest missing field |

### 3) Security Concerns

| Risk | OWASP category (if applicable) | Evidence | Current mitigation | Gap |
|------|--------------------------------|----------|--------------------|-----|
| Local HTTP API command execution | A01 Broken Access Control | `runtime/freehand/src/freehand/server.py`, `RuntimeController.kt` | Loopback bind, random startup token, Bearer header, Host/Origin checks, path-scoped tickets in upstream | Token appears in initial URL string passed on stdout/process args; debug logs may capture launch command (token not in command, returned later) |
| Cleartext traffic | A02 Cryptographic Failures | `AndroidManifest.xml` (`usesCleartextTraffic="false"`), `res/xml/network_security_config.xml`, `server_url.dart` | Cleartext allowed only for `localhost`/`127.0.0.1`; remote manual servers and provider bases require HTTPS; no userinfo in URLs | Dart `http`/`dart:io` may not honor every Android network-security setting; app-layer checks are the primary guard; no pinning |
| Secrets in logs/artifacts | A09 Logging Failures | `RuntimeController.log`, `app/lib/core/diagnostics.dart`, `.github/workflows/security-scan.yml` | Engine logs are redacted at source; diagnostics ZIP and Ask AI re-redact; gitleaks scans history; keys live in private app home | Redaction is best-effort; logs may contain conversation text/paths; manual copy/screenshots are outside app control |
| Dependency supply chain | A06 Vulnerable Components | `requirements.txt`, `app/pubspec.lock`, `runtime/build_runtime.py`, `runtime/ubuntu-archive-keyring.gpg`, `.github/workflows/` | Python wheels pinned with SHA-256 + `--require-hashes`; lockfile enforced in CI; actions pinned by commit SHA; Ubuntu `InRelease` is GPG-verified with the vendored keyring and `Packages.xz` is checked against its signed SHA-256; host CA bundle is required (no unpinned download); rootfs asset trust follows APK signing | CI Python test packages are version-pinned rather than hash-locked; rootfs still trusts the signed APK asset after install |

### 4) Performance and Scaling Concerns

| Concern | Evidence | Current symptom | Scaling risk | Suggested improvement |
|---------|----------|-----------------|-------------|-----------------------|
| Rootfs unpack and first launch | `RuntimeInstaller.kt` stream-based tar/xz extraction | First run 1–2 minutes / ~1 GB disk (`README.md`) | Low disk/old devices may fail install | Already checks free space; consider resumable installs if reports appear |
| Session event stream per chat | `ChatController._listen` keeps one SSE stream per chat | Switching away disposes idle inactive controllers; busy background chats stay live for notifications | Many concurrent busy chats still open streams | Profile on device; consider a shared event hub if background load shows up |
| Large Flutter widget rebuilds | `chat_screen.dart` / `message_view.dart` sizes | Transcript blocks are cached across text deltas; header/error bar rebuild separately; auto-scroll is coalesced per frame | Large conversation UI responsiveness | Profile on device; split long screens and add const widgets as needed |

### 5) Fragile/High-Churn Areas

| Area | Why fragile | Churn signal | Safe change strategy |
|------|-------------|-------------|----------------------|
| `app/lib/ui/chat/chat_screen.dart`, `provider_sheet.dart` | Dense UI/action wiring, model selection/connection state | Recent high churn (git log/high-churn scan) | Add widget/source regression checks; run analyze+tests; incremental diffs |
| `app/lib/state/app_state.dart`, `home_shell.dart` | Connection single-flight, session/model state transitions | Recent high churn | Cover with model readiness/connection tests; be careful with async races |
| `app/android/.../RuntimeController.kt` | PRoot launch modes, process lifecycle, persisted errors | High-churn Kotlin file | Test on device; preserve atomic replacement/fail-closed behavior |
| `runtime/freehand/src/freehand/` sync | Upstream changes + local patches listed in `PATCHES.md` | Upstream moved 0.1.5 → 0.2.1 (many files) | Reapply patches from `PATCHES.md`, run pytest, diff against pinned commit |

### 6) `[ASK USER]` Questions

1. [ASK USER] Should the vendored FreeHand follow the latest release tag (`v0.2.1`) or always track upstream `main` commits (currently pinned to `main` `7796539`, which is after `v0.2.1`)?
2. Resolved: `FREEHAND_CERT_SHA256` is now required by the release workflow and the release certificate fingerprint is configured in GitHub Secrets.
3. [ASK USER] Do you want the generated map refreshed in CI, or kept as a manual snapshot?

### 7) Evidence

- `docs/codebase/.codebase-scan.txt`
- `git log --oneline -25` / high-churn list in scan output
- `runtime/freehand/PATCHES.md`, `runtime/freehand/UPSTREAM`
- `app/android/app/src/main/AndroidManifest.xml`
- `app/lib/state/app_state.dart`
- `runtime/build_runtime.py`
