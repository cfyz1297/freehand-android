# Changelog

## 0.1.3

- MCP servers are read from the list the Freehand API actually returns, so configured
  servers are visible again.
- The foreground service starts before the one-time runtime unpack, so Android does not
  kill the app halfway through.
- Removed the non-functional global reasoning-effort row; effort stays per conversation.
- Tap a changed file in git to stage or unstage it.
- Cleaned analyzer warnings.


## 0.1.2

- Bundle `libtermux-exec.so`, a native dependency of Termux PRoot. Without it PRoot could
  fail to load on the phone.
- Bring back follow-up suggestions and let a queued message be cancelled.
- CI checks every native library in the APK.


## 0.1.1

- PRoot now runs from `nativeLibraryDir` with patched `libtalloc`, so execution does not
  depend on app-data exec permissions. The APK is noticeably more reliable on Android 10+.
- The APK contains `libproot.so`, `libproot-loader.so`, `libtalloc.so` and
  `libandroid-shmem.so`, and CI verifies all of them.
- Tighter first-run layout; real-font CI screenshots.


## 0.1.0

- First release: the real Python Freehand 0.1.3 inside Ubuntu 24.04 + PRoot, running fully
  on ARM64 Android.
- Native Flutter UI: onboarding and one-time runtime install, conversation drawer, streaming
  transcript, tool cards, image attachments, welcome suggestions.
- Workbench: files and previews, changes, git status/commit, interactive terminal.
- Settings: providers and model keys, ChatGPT/Copilot sign-in, theme, accent, reasoning,
  engine logs/restart, skills, MCP servers, archive, phone storage, remote server mode.
- Session tools: pin, archive, rename, branch, rewind, undo, context view, export/share.
- CI: Dart and Python tests, screenshot rendering, embedded runtime, stable signing, APK.
