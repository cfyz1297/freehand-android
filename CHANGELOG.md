# Changelog

## 0.1.9

- Provider connections: add and switch Ollama, LM Studio, Azure, Bedrock, Vertex, gateways
  and any OpenAI-compatible service from the phone, with its own endpoint, model and key.


## 0.1.8

- Skills editor: create a skill from a SKILL.md, edit its text, or remove it. Skills made
  here are immediately available to the model.


## 0.1.7

- New-conversation defaults: choose the provider, model ID and reasoning effort through
  FreeHand's advanced settings API. Existing conversations keep their own configuration.


## 0.1.6

- Inline PDF preview with searchable, scrollable pages, plus share.


## 0.1.5

- Share a conversation as a standalone HTML file, alongside Markdown.


## 0.1.4

- Git panel: switch and create branches, add/remove worktrees, view per-file diffs,
  stage/unstage, commit, fetch/pull/push and stash. Staged files are now detected from
  `git status --porcelain` instead of always showing as unstaged.
- Usage screen in the drawer: spend, input/output tokens and the model for every session.
- Trash screen: deleted conversations are recoverable, or can be purged for good.
- MCP servers list their tools on tap.
- File previews can share the file through Android; HTML files open in the browser; PDFs
  can be shared even without an inline viewer.
- Terminal menu runs the project's saved FreeHand scripts.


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
