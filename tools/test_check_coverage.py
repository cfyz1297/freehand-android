import pytest

from tools.check_coverage import evaluate, main, parse_lcov, summarize

SAMPLE = """SF:lib/core/a.dart
LF:10
LH:9
end_of_record
SF:lib/data/b.dart
LF:20
LH:10
end_of_record
SF:lib/ui/c.dart
LF:20
LH:5
end_of_record
"""


def test_parse_lcov_skips_empty_records():
    rows = parse_lcov(SAMPLE + "SF:lib/empty.dart\nLF:0\nLH:0\nend_of_record\n")
    assert rows == [
        ("lib/core/a.dart", 9, 10),
        ("lib/data/b.dart", 10, 20),
        ("lib/ui/c.dart", 5, 20),
    ]


def test_summarize_filters_by_prefix():
    rows = parse_lcov(SAMPLE)
    assert summarize(rows) == (24, 50, 48.0)
    assert summarize(rows, "lib/core/") == (9, 10, 90.0)
    assert summarize(rows, "lib/missing/") == (0, 0, 0.0)


def test_evaluate_reports_each_failed_floor():
    rows = parse_lcov(SAMPLE)
    failures = evaluate(rows, [("all", "", 50.0), ("core", "lib/core/", 90.0), ("data", "lib/data/", 55.0)])
    assert failures == ["all: 48.0% < 50.0%", "data: 50.0% < 55.0%"]


def test_evaluate_passes_when_above_floors():
    rows = parse_lcov(SAMPLE)
    assert evaluate(rows, [("all", "", 40.0), ("core", "lib/core/", 85.0)]) == []


def test_parse_lcov_rejects_duplicate_file_records():
    with pytest.raises(ValueError, match="duplicate coverage record"):
        parse_lcov(SAMPLE + "SF:lib/core/a.dart\nLF:5\nLH:5\nend_of_record\n")


def test_main_errors_on_missing_empty_or_duplicate_file(tmp_path):
    assert main([str(tmp_path / "missing.info")]) == 2
    empty = tmp_path / "empty.info"
    empty.write_text("", encoding="utf-8")
    assert main([str(empty)]) == 2
    assert main([]) == 2
    duplicate = tmp_path / "duplicate.info"
    duplicate.write_text(SAMPLE + "SF:lib/core/a.dart\nLF:5\nLH:5\nend_of_record\n", encoding="utf-8")
    assert main([str(duplicate)]) == 2


def test_main_passes_and_fails_with_repo_thresholds(tmp_path):
    failing = tmp_path / "failing.info"
    failing.write_text(SAMPLE, encoding="utf-8")
    assert main([str(failing)]) == 1
    passing = tmp_path / "passing.info"
    passing.write_text(
        "SF:lib/core/a.dart\nLF:10\nLH:10\nend_of_record\n"
        "SF:lib/data/b.dart\nLF:10\nLH:9\nend_of_record\n"
        "SF:lib/state/s.dart\nLF:10\nLH:9\nend_of_record\n"
        "SF:lib/ui/c.dart\nLF:10\nLH:8\nend_of_record\n",
        encoding="utf-8",
    )
    assert main([str(passing)]) == 0
