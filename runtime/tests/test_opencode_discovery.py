import sys
from pathlib import Path

SRC = Path(__file__).resolve().parents[1] / "freehand" / "src"
sys.path.insert(0, str(SRC))

from freehand.ui import models_discovery_base  # noqa: E402


def test_opencode_go_models_use_catalog_base():
    assert (
        models_discovery_base("https://opencode.ai/inference/go/openai/v1")
        == "https://opencode.ai/inference/go/v1"
    )
    assert (
        models_discovery_base("https://opencode.ai/inference/openai/v1")
        == "https://opencode.ai/inference/v1"
    )


def test_other_bases_are_unchanged():
    assert models_discovery_base("https://api.openai.com/v1") == "https://api.openai.com/v1"
    assert models_discovery_base("https://opencode.ai/inference/go/v1") == "https://opencode.ai/inference/go/v1"
