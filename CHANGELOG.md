# Changelog

## 0.7.0 - 2026-12-29

- Bundled Freehand updated from 0.1.5 (upstream `a5e3ebe`) to 0.2.1 (upstream
  `7796539`): structured questions, switching connections mid-conversation,
  safer undo/rewind, retrying failed requests, model catalog updates and other
  upstream fixes. Local OpenCode Go and reasoning-effort patches are preserved.
- Structured questions now appear above the composer with selectable options,
  free-text answers and Skip; open answers are reported as drafts so the engine
  keeps non-blocking questions until the turn ends.
- Try again resumes the failed request preserving completed tool results (with
  the old rewind-and-resend fallback when the error has no turn number); the
  session drawer shows a badge for conversations waiting for an answer.
- Image attachments are capped at 8, matching the bundled engine instead of
  silently dropping the ninth image.
- Question tool cards in the activity log show the question title and a question
  icon instead of the raw `request_user_input` name; the session drawer badge
  refreshes as soon as a question arrives.
- Sidebar updates after turns, titles and question changes now fetch only the
  overview, not the full settings and model lists.
- A conversation can switch to a model from another saved connection without
  starting a new chat; the picker opens on the session's own connection and the
  old "connection changed" banner and blocking dialog are gone.
- The Activity screen shows a section for conversations waiting for an answer
  and follows the Russian/English language setting.
- Chat feed actions and status lines (quote, edit, read aloud, retry, compacted
  context and similar) follow the selected language; the activity timer only
  ticks while a tool is still running.
- Search, attachment size errors, queued-message labels and the disconnected
  drawer notice follow the selected language too.
- Localized the remaining Settings, Connections, MCP, Skills, Limits, Workbench,
  Git, Usage, onboarding, provider, picker, session and shell screens (more than
  200 user-facing strings) and removed duplicate entries from Activity's RECENT
  list.
- Chat header and error bar now update while the transcript is pinned to the
  bottom; streaming deltas no longer rebuild the whole screen, auto-scroll is
  coalesced per frame, and the transcript block list is cached across text deltas.
- Terminal polling no longer overlaps requests or leaks a terminal closed during
  startup; stopping the runtime emits one state change instead of two, the
  composer rebuilds once per keystroke, and the drawer has a Waiting filter.
- Switching conversations now disposes idle inactive ChatControllers and their
  SSE streams, while busy background chats stay live for completion
  notifications.
- Replaced redundant source-scan regression checks with behavior tests for
  settings toggles, chat text size, question flow, idle chat disposal and the
  waiting filter.
- Flutter suite: 265 tests at 84.0% line coverage; Python runtime tests: 24
  passed; coverage floors raised to 82/88/90/72.
- Termux PRoot and libtalloc pins updated to 5.1.107.106 and 2.6.0 because
  the previous packages were removed from the Termux repository; their
  SHA-256 hashes are verified by the runtime builder.

## 0.6.2 - 2026-12-16

- Reasoning effort now reaches every request for a conversation: automatic title
  and next-question helper calls keep the selected effort instead of forcing
  `low`, and an effort picked while a reply is running is applied to the next
  model call (a model change still waits for the turn to end).
- The persistent "Freehand is running" notification has a **Stop** action that
  stops the engine without opening the app.
- Chat header updates when the engine names a conversation, instead of staying
  on "New conversation" until the session is reopened.
- Added runtime tests for effort inheritance/OpenCode Go request bodies and a
  widget test for live title updates; Flutter suite is 252 tests at 82.2% line
  coverage.

## 0.6.1 - 2026-12-16

- Fixed the empty model picker: Freehand's `/api/models` returns model IDs as
  strings, and the client now parses string IDs (while still accepting object
  metadata), drops invalid entries, shows the returned IDs as labels and no
  longer renders blank model cards.
- Removed duplicate settings entries: the separate Provider connections row and
  duplicate Connections/Plan limits search results are gone; Models & keys is the
  single settings entry and offers Manage connections for the full editor.
- Models & keys now lets you change a saved API key or sign in again, remove an
  individual key/sign-in, and remove all API keys (including saved per-connection
  keys). ChatGPT/Copilot sign-outs use the engine logout route.
- Connections now use fresh `connection-models` discovery for the model picker
  (with the OpenCode Go fallback), show model IDs returned by providers, and have
  an Update models action that saves the refreshed model list to the connection;
  editing names, endpoints, keys and default models remains available.
- Added regression tests for string model responses, key change/removal/
  remove-all, connection model refresh and duplicate settings; the Flutter suite
  is now 251 tests at 82.2% line coverage. Updated settings/chat screenshot
  baselines after the settings cleanup.

## 0.6.0 - 2026-12-16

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
- Composer: hold the attach button for a full-screen draft editor, navigate `/` and `@`
  suggestions with ↑/↓/Tab/Enter, and close the picker with Esc before stopping a turn.
- Composer attachments: tap `+` to choose the photo library or take a photo with the
  system camera; photos share the 9-image and 4 MB limits and are sent through the
  same Freehand image path. EXIF/XMP/text metadata is stripped from JPEG/PNG/WebP
  before upload (other or malformed image formats are rejected), EXIF orientation
  is preserved, temporary camera files are removed, and lost camera results are
  recovered after Activity recreation.
- Chat: failed turns offer **Try again** (rewind and resend with stored pictures); rewind
  shows Freehand's file preview and asks before overwriting conflicting edits, with
  **Put them back** afterwards; undo reports restored files.
- Chat export adds a ZIP with Markdown and HTML logs; diagnostics produce a shareable ZIP
  of app/engine versions, runtime status and token-redacted engine logs; it also runs
  a local analysis for known failures (storage, startup, TLS, auth, context,
  permissions, busy binaries).
- Image preview now swipes through a group, zooms, and can save or share from the viewer.
- Session drawer adds an All/Running filter and a long-press menu for pin, archive and
  delete with confirmation.
- Voice input streams partial results, cancels cleanly (restoring the draft), and
  read-aloud skips code blocks, tables, inline code and raw URLs; the read-aloud
  language can be System, English or Russian, and a specific installed system voice
  can be picked from Settings. Recognition follows that language and can prefer
  Android's on-device recognizer.
- Screenshot tests now compare the five light-theme screens with the refreshed
  `docs/screenshots` baselines using a small pixel tolerance; the activity screenshot
  was added to the docs.
- Added dark-theme screenshot baselines, motion tests for `AppMotion`/`FadeSlideIn`,
  recognition-service selection (installed Android speech services), and a fail-closed
  GitHub release update check that opens the release page without auto-installing.
- Diagnostics can now send a redacted snapshot to a new chat with the active model
  (**Ask AI**); the prompt is capped and keeps the local findings.
- Settings search now includes individual rows (theme, voice, diagnostics, engine,
  updates and more) and scrolls the settings screen to the chosen row.
- Session drawer adds batch selection: long-press Select, pick conversations, then
  archive or delete the batch with one confirmation.
- Markdown now renders LaTeX formulas with `flutter_math_fork` (`$...$`,
  `$$...$$`, `\(...\)`, `\[...\]`); currency, inline/fenced code and escaped
  dollars/ranges stay plain text, malformed formulas fall back to their source,
  macro definitions are not expanded, and overly long inputs are not parsed as
  TeX. In GFM tables a pipe inside math is written `\|`, as in code spans. The
  renderer moved from the discontinued `flutter_markdown` package to
  `flutter_markdown_plus`; model images still use the safe placeholder builder
  and never auto-fetch.
- Assistant replies can be shared as a PNG card from the message actions, with a
  light/dark preview, the preceding question, Markdown/math answer, model, date and
  Freehand branding. Card text is redacted for common secrets and local paths,
  answers are capped at 4000 characters / 80 lines (long answers render as a
  plain-text excerpt so Markdown/math is not cut mid-block), and model images still
  never auto-fetch.
- CI now enforces Flutter line coverage floors with `tools/check_coverage.py`
  (80% overall, 85% `lib/core`, 80% `lib/data`, 65% `lib/state`) and runs the
  gate's own tests. Added native-channel tests for the runtime bridge and the
  OpenCode Go fallback catalog plus widget/unit tests for settings/data screens,
  provider/session/model/workbench sheets, pickers, onboarding, activity, API
  helpers and timeline events; measured coverage is 82.1% overall (6745/8215),
  89.7% core, 94.0% data, 70.1% state with 246 Flutter tests.
- Connection and session lifecycle is now hardened: switching servers or a failed
  manual connection restores the previous client/credentials, an in-flight
  connect is cancelled by logout/disconnect, stale refreshes cannot overwrite the
  new server, session creation aborts or cleans up if the client changes, and
  HomeShell clears stale drafts/palette while ignoring late palette and file
  responses. Added focused `ChatController`/`AppState`/`HomeShell` race tests.
- Session drawer batch selection now also pins or unpins the chosen conversations
  from the batch menu and exports the selected conversations as one ZIP with
  Markdown/HTML logs.
- Engine settings add Reset Linux runtime (keeps conversations and keys) and Delete local
  data (explicit destructive confirmation); process replacement no longer races state.
- Runtime requirements now pin the optional Copilot SDK and Google auth wheels, so the
  advertised Copilot and Vertex sign-in paths are installed; the OpenCode session-header
  patch has its own regression test.
- Security audit (two review passes): model markdown images no longer fetch URLs or local
  files automatically; remote manual servers and custom provider endpoints require HTTPS
  (cleartext only for loopback); diagnostics and native engine logs redact more token
  shapes, OAuth fields and headers; legacy token migration fails closed; deleting all
  local data also clears the manual server URL and Keystore token; rootfs installation
  verifies the asset SHA-256 and blocks symlink traversal; release workflow requires
  signing secrets, verifies a non-debug certificate and pins actions by commit SHA.
- Code review fixes: Edit last rewinds the right message and restores it on failed retry;
  failed sends keep the draft and double-send is blocked; rewrite/retry failures return
  text and pictures to the composer; VoiceBridge no longer hangs when TTS init fails;
  batch selection prunes hidden sessions and handles partial failures; speech callbacks
  are generation-guarded; update checker validates tags and prerelease ordering; rewind
  restores the message to the composer. Reports: `docs/security-review-0.6.0.md`,
  `docs/review-0.6.0.md`.
- `app/pubspec.lock` is now kept in the repository and CI/release run
  `flutter pub get --enforce-lockfile`.
- Full-tree review and security audit fixes: runtime updates/reset and home
  preparation no longer follow guest symlinks; Ubuntu runtime packages are
  installed only after GPG-verifying signed `InRelease` metadata and checking the
  signed `Packages.xz` SHA-256 (vendored archive keyring, fail-closed host CA
  bundle); CI PR builds no longer receive release-signing secrets, release
  signing secrets are scoped to signing steps, and the release certificate
  SHA-256 fingerprint is mandatory and checked exactly; CI Python test
  dependencies are pinned; JPEG sanitization rejects incomplete scans and drops
  metadata after EOI or between progressive scans; `SearchScreen` ignores stale
  responses and clears old results while loading; controllers in dialogs and
  sheets are disposed with `ControlledDialog`; release notes are bilingual and
  checked into `docs/release-notes/v0.6.0.md`. Reports updated in
  `docs/review-0.6.0.md` and `docs/security-review-0.6.0.md`.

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
