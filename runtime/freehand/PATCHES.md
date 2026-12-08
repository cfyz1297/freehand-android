# Local patches to upstream Freehand

- `src/freehand/runtime/providers.py`: when the OpenAI-compatible base URL points at
  OpenCode Go (`opencode.ai/inference/go/...`), send the `x-opencode-session` header that
  Go uses for routing and prompt-cache continuity. The value is derived deterministically
  from the Freehand session, so it is stable across turns.
