# Changelog

## Unreleased

- Bundled Freehand updated from 0.1.3 to 0.1.5 (upstream `a5e3ebe`): ACP sessions,
  safer web token and file permissions, stream stall timeouts, undo/rewind protection,
  Anthropic-compatible parallel tool results, Mistral reasoning, image attachment
  optimization and other upstream fixes. Local OpenCode Go patches are preserved.
- Python runtime wheels are pinned with SHA-256 hashes and installed with
  `--require-hashes`; both aarch64 manylinux tags are accepted for Pillow 13.
- Manual remote server tokens are stored encrypted with an Android Keystore AES-GCM
  key (`TokenVault`); legacy plaintext tokens migrate once and failed vault writes
  fail closed.
- Voice input in the composer via the system speech recognizer (microphone permission
  requested on first use), plus configurable per-event notifications for finished
  turns and failures.
- Hardware keyboard setting "Send with Enter" (Shift+Enter for a new line), and the
  All features hub opens the active conversation's workbench.
- dsh-go parity/spec documents brought up to date with the shipped functionality and
  upstream Freehand boundaries.

## 0.5.3

- The connection model field is now a selector: tap it to pick from the provider
  list (with the OpenCode Go fallback); no model ID typing.
- The custom OpenCode form uses the same tap-to-choose selector.


## 0.5.2

- OpenCode Go model discovery now asks `/inference/go/v1/models` instead of the chat
  `/openai/v1/models` path, which returned HTTP 403 with a valid Go key.
- The model picker falls back to the built-in OpenCode Go catalog when the key is
  allowed to chat but not to list models, so choosing a model no longer requires typing.
- Connections and the custom-provider form also use the fallback list; 403 explains
  the Go subscription/workspace requirement.


## 0.5.1

- Fix: the model picker opened from a connection now opens that connection, not the
  globally active one.
- Fix: switching to an OpenCode Go (or other) connection sends the picked model during
  activation, so the new session really uses it; the choice is saved on the connection.
- Fix: failed model discovery is shown for the connection instead of hiding it.
- Removed the duplicate “New conversation defaults” model/provider screen; the chat
  picker and Connections are the single place to choose models.


## 0.5.0

- Settings search, haptics and sound switches.
- Read aloud for replies through Android TextToSpeech.
- Copy output from tool and shell cards.
- Error notifications in the background.
- All features hub and regression coverage for the batch.


## 0.4.0

- Model picker rebuilt after dsh-go: channels, searchable cards, instant apply,
  favourites and recents per connection, effort pills, Manage connections.
- Custom connections are visible and selectable; choosing a model from another
  connection activates it and starts a fresh conversation on the right provider.
- Composer: Steer / Interrupt and send / Queue by long-press; queued messages can be
  sent now or undone; Ctrl/Cmd+Enter sends; Esc twice stops; nine attachments.
- Chat: regenerate the last answer, quote or edit the last message, chat text size.
- Settings: provider test, All features hub, Russian localization additions.
- Setup: persistent errors/logs, atomic PRoot replacement, reconnect instead of
  starting a second engine after the first is ready.


## 0.3.6

- Composer send modes like dsh-go: long-press Send to choose Steer, Interrupt and send,
  or Queue; the footer shows and changes the current mode.


## 0.3.5

- Model picker remembers recent models and lets you star favourites per connection,
  like dsh-go; quick chips appear above the model grid.


## 0.3.4

- Rebuilt the model picker after dsh-go: grouped by connection channel, searchable model
  cards, immediate selection, effort pills and a Manage connections link.
- Same grouped picker is used from the connection editor in Settings.


## 0.3.3

- A model picked in a conversation after switching connections now starts a fresh
  conversation on the active connection. Sending is blocked with a clear banner while
  the open session still belongs to the old provider, so a DeepSeek pick cannot answer
  as Claude.


## 0.3.2

- Fixed "add a model" still blocking the composer for an active OpenCode/custom
  connection: readiness is read from `overview.ready` (`/api/state`), because
  `/api/settings` has no `ready` field. Added a regression test.


## 0.3.1

- Fixed the ready-engine-to-onboarding loop: two connection attempts could close each
  other's HTTP client. Connecting is now single-flight and keeps the previous client
  until the new one answers.
- If the engine is running but the UI cannot load its state, the error screen offers
  Reconnect instead of starting another engine.


## 0.3.0

- Setup progress is written to the persistent engine log every 5%, so a setup that
  stops at 100% leaves a trace instead of an empty log.
- The PRoot fallback replacement unlinks the executing inode before moving the new
  binary, covering the last ETXTBSY path.


## 0.2.9

- The engine log is reachable from the first screen, not only after an error, and is
  read from disk so it survives an app restart.


## 0.2.8

- Saved connections now appear under Models & keys, can be activated with one tap and
  their model can be changed from a searchable list.
- Setup failures survive an app restart: the error and the engine log are persisted, and
  an interrupted first-time unpack no longer silently drops back to the start button.


## 0.2.7

- Fixed startup failing with `ETXTBSY (Text file busy)`: PRoot assets are now compared
  with the installed copy and replaced by atomic rename instead of truncating a binary
  that may still be executing (for example an orphaned server from the previous app run).


## 0.2.6

- OpenCode Go requests carry the required `x-opencode-session` header for routing and
  prompt caching.
- The model selector loads the correct OpenCode catalog URL for Go
  (`/inference/go/v1/models`) and Console (`/inference/v1/models`).


## 0.2.5

- OpenCode model picker: load the Go/Console catalog with the key and choose a model
  from a searchable list with context size, instead of typing an ID.


## 0.2.4

- PRoot's Termux `RUNPATH` is rewritten to `$ORIGIN`, so the app-data copy finds
  `libtalloc` and `libandroid-shmem` without Termux installed.
- The default launch tries app-data direct execution first (as Termux does), with the
  linker and native-library variants as fallbacks; each attempt now times out in 60 s.


## 0.2.3

- PRoot launch now tries four combinations automatically (app-data/native libraries,
  direct/linker execution) and remembers the one that worked on this ROM. This targets
  the 100%-then-reset startup failure.


## 0.2.2

- OpenCode Go usage: paste the Go key in Plan limits to see the 5-hour, weekly and
  monthly meters straight from OpenCode (the key is not stored).
- Russian conversation menu and startup error screen.


## 0.2.1

- OpenCode Go subscription keys use `https://opencode.ai/inference/go/openai/v1`
  (Console and arbitrary compatible endpoints stay editable in the same dialog).
- Russian conversation menu, error screen and language picker.
- Softer reset labels for provider limits.


## 0.2.0

- Fixed the first start after unpacking: PRoot is now launched through the Android linker
  from app storage, with a delayed retry; failures show the engine log instead of silently
  returning to the setup screen.
- The About screen shows the real app version, not the bundled FreeHand version.
- Models & keys has an OpenCode Zen / custom OpenAI-compatible key flow (editable base URL
  and model).
- Local notifications when a turn finishes in the background.
- Russian UI for onboarding, chat, navigation and settings (system locale).
- Plan limits and workspace cleanup screens.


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
