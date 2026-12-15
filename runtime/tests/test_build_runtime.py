"""Unit checks for the runtime builder's parsing helpers."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import build_runtime  # noqa: E402


def test_parse_packages_keeps_fields_and_continuations():
    text = """Package: git
Version: 1:2.43
Depends: libc6 (>= 2.34),
 libcurl3t64-gnutls
Filename: pool/main/g/git/git_1_arm64.deb
SHA256: abc

Package: other
Version: 1
Filename: pool/main/o/other/other_1_all.deb
SHA256: def
"""
    parsed = build_runtime.parse_packages(text)
    assert set(parsed) == {"git", "other"}
    assert parsed["git"]["Depends"] == "libc6 (>= 2.34), libcurl3t64-gnutls"
    assert parsed["git"]["Filename"].endswith("git_1_arm64.deb")


def test_runtime_pins_are_consistent():
    assert build_runtime.PYTHON_VERSION.startswith("3.12")
    assert build_runtime.PROOT_VERSION
    assert len(build_runtime.UBUNTU_SHA) == 64
    assert len(build_runtime.PYTHON_SHA) == 64
    package = build_runtime.ROOT / "freehand" / "src" / "freehand"
    assert (package / "cli.py").is_file()
    upstream = dict(
        line.split("=", 1)
        for line in (build_runtime.ROOT / "freehand" / "UPSTREAM").read_text().splitlines()
        if "=" in line
    )
    assert build_runtime.FREEHAND_VERSION == upstream["version"]
    assert f'__version__ = "{upstream["version"]}"' in (package / "__init__.py").read_text()


def test_requirements_are_pinned():
    text = (build_runtime.ROOT / "freehand" / "requirements.txt").read_text()
    lines = [line.strip() for line in text.splitlines() if line.strip() and not line.strip().startswith("#")]
    packages = [line for line in lines if "==" in line]
    hashes = [line for line in lines if line.startswith("--hash=sha256:")]
    assert any(line.startswith("anthropic==") for line in packages)
    assert any(line.startswith("prompt_toolkit==") for line in packages)
    assert any(line.startswith("Pillow==") for line in packages)
    assert len(packages) == len(hashes) and packages
    assert "--require-hashes" in (build_runtime.ROOT / "build_runtime.py").read_text()
