#!/usr/bin/env python3
"""Fail CI when Flutter line coverage drops below the agreed floors."""

from __future__ import annotations

import sys
from pathlib import Path

# (label, path prefix, minimum percent). Ratchet these up as tests are added.
THRESHOLDS = [
    ("overall", "", 80.0),
    ("lib/core", "lib/core/", 85.0),
    ("lib/data", "lib/data/", 80.0),
    ("lib/state", "lib/state/", 65.0),
]


def parse_lcov(text: str) -> list[tuple[str, int, int]]:
    rows: list[tuple[str, int, int]] = []
    seen: set[str] = set()
    source = None
    lines_found = 0
    lines_hit = 0
    for line in text.splitlines():
        if line.startswith("SF:"):
            source = line[3:]
        elif line.startswith("LF:"):
            lines_found = int(line[3:])
        elif line.startswith("LH:"):
            lines_hit = int(line[3:])
        elif line.startswith("end_of_record") and source:
            if lines_found > 0:
                if source in seen:
                    raise ValueError(f"duplicate coverage record: {source}")
                seen.add(source)
                rows.append((source, lines_hit, lines_found))
            source = None
            lines_found = 0
            lines_hit = 0
    return rows


def summarize(rows: list[tuple[str, int, int]], prefix: str = "") -> tuple[int, int, float]:
    selected = [row for row in rows if row[0].startswith(prefix)]
    hit = sum(row[1] for row in selected)
    found = sum(row[2] for row in selected)
    return hit, found, (hit * 100.0 / found if found else 0.0)


def evaluate(rows: list[tuple[str, int, int]], thresholds=THRESHOLDS) -> list[str]:
    failures = []
    for label, prefix, minimum in thresholds:
        _, _, percent = summarize(rows, prefix)
        if percent < minimum:
            failures.append(f"{label}: {percent:.1f}% < {minimum:.1f}%")
    return failures


def main(argv: list[str] | None = None) -> int:
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 1:
        print("usage: check_coverage.py path/to/lcov.info", file=sys.stderr)
        return 2
    path = Path(args[0])
    if not path.is_file():
        print(f"coverage file not found: {path}", file=sys.stderr)
        return 2
    try:
        rows = parse_lcov(path.read_text(encoding="utf-8"))
    except ValueError as error:
        print(error, file=sys.stderr)
        return 2
    if not rows:
        print("no coverage records found", file=sys.stderr)
        return 2
    for label, prefix, minimum in THRESHOLDS:
        hit, found, percent = summarize(rows, prefix)
        print(f"{label}: {percent:.1f}% ({hit}/{found}), floor {minimum:.1f}%")
    failures = evaluate(rows)
    if failures:
        print("coverage gate failed: " + "; ".join(failures), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
