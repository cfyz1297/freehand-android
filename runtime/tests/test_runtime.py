"""End-to-end checks for the Python harness that ships inside the APK.

These run on the build host, not on Android: they start the real `freehand web` server from
the vendored package over a temporary HOME, then exercise the same HTTP API the Flutter app uses.
"""
from __future__ import annotations

import json
import os
import signal
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
SRC = REPO / "runtime" / "freehand" / "src"


def free_env(home: Path) -> dict[str, str]:
    env = {
        "HOME": str(home),
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
        "PYTHONPATH": str(SRC),
        "PYTHONUNBUFFERED": "1",
        "LANG": "C.UTF-8",
        "PYTHONDONTWRITEBYTECODE": "1",
    }
    return env


@pytest.fixture(scope="module")
def server(tmp_path_factory):
    home = tmp_path_factory.mktemp("freehand-home")
    (home / "workspace").mkdir()
    process = subprocess.Popen(
        [sys.executable, "-c", "from freehand.cli import main; raise SystemExit(main())",
         "web", "--json", "--no-open", "--port", "0"],
        cwd=home, env=free_env(home), stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
        start_new_session=True,
    )
    line = process.stdout.readline()
    if not line:
        stderr = process.stderr.read() if process.stderr else ""
        process.kill()
        pytest.fail(f"freehand web exited before announcing its address:\n{stderr}")
    info = json.loads(line)
    state = {"url": info["url"].split("/?token=")[0], "token": info["url"].split("token=", 1)[1].strip(),
             "home": home, "process": process}
    yield state
    try:
        os.killpg(process.pid, signal.SIGTERM)
        process.wait(timeout=15)
    except ProcessLookupError:
        pass
    except subprocess.TimeoutExpired:
        os.killpg(process.pid, signal.SIGKILL)


def api(server, path: str, body: dict | None = None):
    request = urllib.request.Request(
        server["url"] + path,
        data=None if body is None else json.dumps(body).encode(),
        method="GET" if body is None else "POST",
        headers={
            "Authorization": "Bearer " + server["token"],
            "Content-Type": "application/json",
            "Accept": "application/json",
        },
    )
    with urllib.request.urlopen(request, timeout=20) as response:
        raw = response.read()
        return response.status, json.loads(raw) if raw[:1] in (b"{", b"[") else raw


def test_harness_imports_and_reports_version():
    out = subprocess.check_output(
        [sys.executable, "-c", "import freehand; print(freehand.__version__)"],
        env=free_env(Path("/tmp")), text=True,
    ).strip()
    assert out == "0.2.1"


def test_prompt_is_the_small_contract():
    prompt = (SRC / "freehand" / "prompt.md").read_text(encoding="utf-8")
    assert "coding agent" in prompt
    assert "Tool: bash" in prompt
    assert len(prompt.splitlines()) < 40


def test_ping_and_state(server):
    status, ping = api(server, "/api/ping")
    assert status == 200
    assert ping["version"] == "0.2.1"
    status, overview = api(server, "/api/state")
    assert status == 200
    assert overview["version"] == "0.2.1"
    assert "no_project" in overview
    # The folder the server was started in is listed, even before it has sessions.
    assert all(isinstance(project, dict) for project in overview["projects"])


def test_create_session_and_read_history(server):
    status, created = api(server, "/api/sessions", {"no_project": True})
    assert status == 200, created
    sid = created["id"]
    status, one = api(server, f"/api/sessions/{sid}")
    assert status == 200
    assert one["state"]["id"] == sid
    assert one["state"]["request_user_input"] is False
    assert one["history"] == []
    status, changes = api(server, f"/api/sessions/{sid}/changes")
    assert status == 200
    assert changes["files"] == []
    # A no-project session lives in a persistent workspace.
    cwd = Path(one["state"]["cwd"])
    assert cwd.is_dir()
    assert Path(server["home"]).resolve() in cwd.resolve().parents


def test_events_stream_starts_with_hello(server):
    status, created = api(server, "/api/sessions", {"no_project": True})
    sid = created["id"]
    request = urllib.request.Request(
        server["url"] + f"/api/sessions/{sid}/events",
        headers={"Authorization": "Bearer " + server["token"], "Accept": "text/event-stream"},
    )
    with urllib.request.urlopen(request, timeout=10) as response:
        assert response.status == 200
        buffer = b""
        while b"\n\n" not in buffer:
            chunk = response.read(1)
            if not chunk:
                break
            buffer += chunk
        text = buffer.decode()
    payload = text.split("data: ", 1)[1].split("\n", 1)[0]
    event = json.loads(payload)
    assert event["type"] == "hello"
    assert event["state"]["id"] == sid


def test_terminal_round_trip(server):
    status, created = api(server, "/api/sessions", {"no_project": True})
    sid = created["id"]
    status, term = api(server, "/api/workbench/terminal", {"session": sid, "action": "start"})
    assert status == 200
    terminal_id = term["id"]
    api(server, "/api/workbench/terminal", {
        "session": sid, "action": "input", "id": terminal_id, "text": "printf freehand-ok\\n\r",
    })
    output = ""
    deadline = time.time() + 8
    while time.time() < deadline:
        status, listing = api(server, "/api/workbench/terminals?session=" + sid)
        output = "".join(item.get("output", "") for item in listing["items"])
        if "freehand-ok" in output:
            break
        time.sleep(0.2)
    assert "freehand-ok" in output
    api(server, "/api/workbench/terminal", {"session": sid, "action": "close", "id": terminal_id})


def test_login_validation(server):
    status, settings = api(server, "/api/settings")
    assert status == 200
    assert all(not credential["present"] for credential in settings["credentials"])
    # An empty key is refused without touching the network.
    with pytest.raises(urllib.error.HTTPError) as error:
        api(server, "/api/login", {"service": "openai", "key": ""})
    assert error.value.code in (400, 409)


def test_search_returns_empty_for_no_sessions(server):
    status, result = api(server, "/api/search?q=nothing-matches-this")
    assert status == 200
    assert isinstance(result["hits"], list)
    assert result["projects"] == []


def test_free_port_is_reachable(server):
    host = server["url"].split("//", 1)[1].split(":")[0]
    port = int(server["url"].rsplit(":", 1)[1])
    with socket.create_connection((host, port), timeout=5):
        pass
