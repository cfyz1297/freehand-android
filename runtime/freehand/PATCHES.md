# Local patches to upstream Freehand

- `src/freehand/runtime/providers.py`: when the OpenAI-compatible base URL points at
  OpenCode Go (`opencode.ai/inference/go/...`), send the `x-opencode-session` header that
  Go uses for routing and prompt-cache continuity. The value is derived deterministically
  from the Freehand session, so it is stable across turns.
- `src/freehand/ui.py`: `models_discovery_base()` asks OpenCode Go/Console for
  `/inference/go/v1/models` (or `/inference/v1/models`) instead of the chat
  `/openai/v1/models` path, which returns HTTP 403 even with a valid key.
- `src/freehand/control.py`, `src/freehand/session.py`, `src/freehand/suggestions.py`:
  a reasoning effort picked during a turn reaches the next model call, and the
  automatic title and next-question helper calls keep the session's effort instead
  of forcing `low`, so provider logs match the effort shown in the app.
- `src/freehand/session.py`: `request_user_input` defaults to off because the Android
  interface cannot display or answer structured questions yet; without this a
  `wait=true` question blocks the turn until Stop. Remove once the app has a question UI.
