import hashlib
import sys
from pathlib import Path
from types import SimpleNamespace

SRC = Path(__file__).resolve().parents[1] / "freehand" / "src"
sys.path.insert(0, str(SRC))

from freehand.runtime import providers  # noqa: E402


class _Agent:
    def __init__(self, api_base: str, session_id: str = "session-1"):
        self.cfg = {"api_base": api_base, "model": "test-model"}
        self.meta = {"session_id": session_id}
        self.sent: list[dict] = []

    def sending(self, body, kind):
        self.sent.append(body)


def _capture(monkeypatch):
    seen: dict[str, object] = {}

    def fake_post(agent, url, headers, body, read_stream):
        seen["url"] = url
        seen["headers"] = dict(headers)
        return {"choices": [{"message": {"content": "ok"}, "finish_reason": "stop"}]}

    monkeypatch.setattr(providers, "_post", fake_post)
    chat = providers.Chat()
    chat.body = lambda agent: {}
    return chat, seen


def test_opencode_go_request_has_stable_session_header(monkeypatch):
    chat, seen = _capture(monkeypatch)
    agent = _Agent("https://opencode.ai/inference/go/openai/v1", "session-1")
    chat.send(agent, "secret", "messages")
    expected = "ses_" + hashlib.sha256(b"session-1").hexdigest()[:32]
    assert seen["headers"]["x-opencode-session"] == expected
    assert seen["headers"]["Authorization"] == "Bearer secret"
    assert seen["url"] == "https://opencode.ai/inference/go/openai/v1/chat/completions"

    chat2, seen2 = _capture(monkeypatch)
    chat2.send(_Agent("https://opencode.ai/inference/go/openai/v1", "session-1"), "secret", "messages")
    assert seen2["headers"]["x-opencode-session"] == expected


def test_session_header_follows_the_session_id(monkeypatch):
    chat, seen = _capture(monkeypatch)
    chat.send(_Agent("https://opencode.ai/inference/go/openai/v1", "session-2"), "secret", "messages")
    assert seen["headers"]["x-opencode-session"] != "ses_" + hashlib.sha256(b"session-1").hexdigest()[:32]


def test_other_gateways_do_not_get_the_opencode_header(monkeypatch):
    chat, seen = _capture(monkeypatch)
    chat.send(_Agent("https://api.openai.com/v1"), "secret", "messages")
    assert "x-opencode-session" not in seen["headers"]


def test_openrouter_keeps_its_own_session_header(monkeypatch):
    chat, seen = _capture(monkeypatch)
    import uuid

    sid = str(uuid.uuid4())
    chat.send(_Agent("https://openrouter.ai/api/v1", sid), "secret", "messages")
    assert seen["headers"]["x-session-id"] == sid
    assert "x-opencode-session" not in seen["headers"]
