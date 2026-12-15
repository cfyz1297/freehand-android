# Architecture

Freehand for Android is a native mobile front end around the **real Python Freehand**
runtime. Nothing of the agent loop is reimplemented in Dart.

## Process model

1. `RuntimeInstaller` (Kotlin) unpacks `assets/runtime/rootfs-arm64.tar.xz` into
   `files/runtime/rootfs` on first launch. The user's home (`files/freehand/home`) is
   bind-mounted over `/root`, so runtime updates never touch conversations or keys.
2. `RuntimeController` starts Termux PRoot with the Ubuntu root filesystem and runs:
   `/opt/python/bin/python3 -c 'from freehand.cli import main; ...' web --json --no-open --port 0`
3. Freehand prints one JSON line with its loopback URL and token. The controller parses it,
   reports `running` over an EventChannel, and starts a foreground service so Android keeps
   the process alive while a turn is running.
4. The Flutter client talks to the same HTTP/SSE API the official web UI uses.

The app never imports FreeHand internals. Anything the original web interface can do through
its API is available to the phone; new Freehand releases can be dropped in by updating
`runtime/freehand`.

## Runtime content

| Path | Contents |
|---|---|
| `/opt/python` | python-build-standalone CPython 3.12 (glibc, aarch64) |
| `/opt/freehand/freehand` | vendored upstream package (MIT), pinned commit |
| `/opt/freehand/deps` | pinned manylinux aarch64 wheels (rich, prompt_toolkit, anthropic, …) |
| `/usr/bin/git` + libs | current Ubuntu arm64 packages, resolved at build time |
| `/root` | bind mount from app storage: `.freehand`, `workspace`, shell and git config |

`runtime/build_runtime.py` assembles all of this without executing foreign binaries. It
downloads pinned Ubuntu Base, CPython and Termux PRoot packages, resolves current Ubuntu
packages from `ports.ubuntu.com`, installs wheels with `--platform manylinux2014_aarch64`,
and produces a deterministic `.tar.xz` plus `manifest.json`.

## Why PRoot and targetSdk 28

Android blocks `execve` from app-writable storage for apps targeting API 29+. Termux's PRoot
and the guest glibc loaders need exactly that, so the app deliberately targets 28 and is
distributed as a sideloaded APK. PRoot also needs `PROOT_LOADER`, `PROOT_TMP_DIR` and a
Bionic copy of `libtalloc` / `libandroid-shmem`; those are shipped as assets and extracted
next to the PRoot binary.

## UI layers

- `lib/data` — HTTP/SSE client, typed models, transcript reducer (`ChatTimeline`).
- `lib/state` — `AppState` (engine, connection, settings, sessions) and `ChatController`
  (one live event subscription per conversation, reconnect with backoff).
- `lib/ui` — theme and motion, onboarding, drawer, chat, composer, workbench, settings.
- Kotlin — runtime install/launch, service, channels (`RuntimeController`,
  `VoiceBridge` for TTS, `SpeechBridge` for speech input, `TokenVault` for the
  Keystore-encrypted manual server token). No agent logic.

## Tests

- Pure Dart tests cover the SSE parser, models, formatting, the transcript reducer and the
  HTTP client (including a streamed SSE response).
- Widget tests cover the welcome screen, composer, Markdown and activity rendering; a
  screenshot test renders the real screens with the real fonts into `build/screenshots`.
- Python tests start the vendored `freehand web` over a temporary HOME and exercise ping,
  state, session creation, SSE and the terminal API.
- CI runs analyze + all tests before building the runtime and APK.
