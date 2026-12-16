import json
import sys
import threading
from pathlib import Path

SRC = Path(__file__).resolve().parents[1] / "freehand" / "src"
sys.path.insert(0, str(SRC))

from freehand import control, export, session  # noqa: E402
from freehand import suggestions as suggestions_module  # noqa: E402
from freehand.runtime import agent as agent_module  # noqa: E402
from freehand.runtime import providers  # noqa: E402
from freehand.suggestions import Suggestions  # noqa: E402


class _Provider:
    def user(self, content):
        return {"role": "user", "content": content}

    def digest(self, response, plan):
        return None, [], "Background reply"


class _BackgroundAgent:
    seen: list[dict] = []

    def __init__(self, home):
        self.cfg = json.loads((Path(home) / "config.json").read_text(encoding="utf-8"))
        _BackgroundAgent.seen.append(dict(self.cfg))
        self.provider = _Provider()
        self.log_to_stderr = False

    def start(self):
        pass

    def call_model(self):
        return {}

    def credentials(self):
        return "token", "api_key"

    def _check_cancel(self):
        pass

    def _send_once(self, token, kind):
        return {"status": "completed"}


def _session_dir(tmp_path: Path, effort: str) -> Path:
    d = tmp_path / "session"
    d.mkdir()
    (d / "session.json").write_text(json.dumps({"title": ""}), encoding="utf-8")
    (d / "config.json").write_text(json.dumps({
        "provider": "openai-chat",
        "model": "deepseek-v4.1-flash",
        "reasoning_effort": effort,
    }), encoding="utf-8")
    return d


def test_auto_title_keeps_the_sessions_selected_effort(tmp_path, monkeypatch):
    _BackgroundAgent.seen.clear()
    d = _session_dir(tmp_path, "high")
    monkeypatch.setattr(agent_module, "Agent", _BackgroundAgent)
    monkeypatch.setattr(export, "timeline", lambda _: [
        {"kind": "user", "text": "hello"},
        {"kind": "assistant", "text": "hi"},
    ])

    assert session.auto_title(d) == "Background reply"
    assert _BackgroundAgent.seen[0]["reasoning_effort"] == "high"
    assert json.loads((d / "session.json").read_text(encoding="utf-8"))["title"] == "Background reply"


def test_next_question_suggestion_keeps_the_sessions_selected_effort(tmp_path, monkeypatch):
    _BackgroundAgent.seen.clear()
    monkeypatch.setattr(suggestions_module, "Agent", _BackgroundAgent)
    published = []
    suggestion = Suggestions(tmp_path / "suggestion.json", published.append)
    suggestion.save({"turn": "t1", "status": "pending", "text": ""})
    stop = threading.Event()
    suggestion.stop = stop

    suggestion.work("t1", {
        "provider": "openai-chat",
        "model": "deepseek-v4.1-flash",
        "reasoning_effort": "high",
    }, "context", stop)

    assert _BackgroundAgent.seen[0]["reasoning_effort"] == "high"
    assert published[0]["text"] == "Background reply"


def test_effort_selected_during_a_turn_applies_to_the_next_call(tmp_path, monkeypatch):
    class _Agent:
        def __init__(self):
            self.cfg = {"model": "deepseek-v4.1-flash", "reasoning_effort": "low",
                        "provider": "openai-chat", "connection_id": "current"}

    class _Controller:
        def __init__(self):
            self.dir = tmp_path
            self.pending = {}
            self.agent = _Agent()
            self.lock = threading.RLock()
            self.busy = True
            self.suggestions = type("Suggestions", (), {"cancel": lambda self: None})()

        def mine(self):
            pass

    (tmp_path / "config.json").write_text(json.dumps({
        "model": "deepseek-v4.1-flash", "reasoning_effort": "low", "provider": "openai-chat",
    }), encoding="utf-8")
    saved = []
    monkeypatch.setattr(session, "save_session_setting", lambda cfg, key, value: saved.append((key, value)))
    controller = _Controller()

    control.Controller.configure(controller, "reasoning_effort", "high")

    assert controller.agent.cfg["reasoning_effort"] == "high"
    assert controller.pending == {}
    assert saved == [("reasoning_effort", "high")]


def test_effort_waits_when_a_model_change_is_pending(tmp_path, monkeypatch):
    class _Controller:
        def __init__(self):
            self.dir = tmp_path
            self.pending = {"model": "deepseek-v4-pro"}
            self.agent = type("Agent", (), {
                "cfg": {"model": "deepseek-v4.1-flash", "reasoning_effort": "low",
                        "provider": "openai-chat", "connection_id": "current"},
            })()
            self.lock = threading.RLock()
            self.busy = True
            self.suggestions = type("Suggestions", (), {"cancel": lambda self: None})()

        def mine(self):
            pass

    monkeypatch.setattr(session, "save_session_setting", lambda cfg, key, value: None)
    controller = _Controller()

    control.Controller.configure(controller, "reasoning_effort", "high")

    assert controller.pending["reasoning_effort"] == "high"
    assert controller.agent.cfg["reasoning_effort"] == "low"


def test_opencode_go_chat_request_carries_the_selected_effort():
    agent = type("Agent", (), {
        "cfg": {"api_base": "https://opencode.ai/inference/go/openai/v1",
                "model": "deepseek-v4.1-flash", "reasoning_effort": "high", "stream": False},
        "items": [], "prompt": "test", "tools": [],
    })()

    body = providers.Chat().body(agent)

    assert body["reasoning_effort"] == "high"
    assert body["thinking"] == {"type": "enabled"}
