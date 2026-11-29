import json
from pathlib import Path

import pytest

from dawn_welcome import whatsnew

REPO_NOTES = Path(__file__).resolve().parents[3] / "whatsnew.json"


def write(tmp_path, data):
    p = tmp_path / "whatsnew.json"
    p.write_text(json.dumps(data))
    return p


def test_sections_keep_order_and_skip_empty():
    e = {"version": "2.0", "date": "2026-11-29", "new": ["a"], "fixed": [], "changed": ["c"], "removed": []}
    assert whatsnew.sections(e) == [
        {"key": "new", "title": "New", "items": ["a"]},
        {"key": "changed", "title": "Changed", "items": ["c"]},
    ]


def test_dates_read_like_people_write_them():
    assert whatsnew.nice_date("2026-11-29") == "29 November 2026"
    assert whatsnew.nice_date("2026-03-05") == "5 March 2026"
    assert whatsnew.nice_date("soon") == "soon"


def test_load_returns_newest_first_with_display_fields(tmp_path):
    p = write(tmp_path, [
        {"version": "1.0", "date": "2026-11-01", "new": ["x"]},
        {"version": "2.0", "date": "2026-11-29", "fixed": ["y"]},
    ])
    out = whatsnew.load(p)
    assert [e["version"] for e in out] == ["2.0", "1.0"]
    assert out[0]["dateText"] == "29 November 2026"
    assert out[0]["sections"] == [{"key": "fixed", "title": "Fixed", "items": ["y"]}]


def test_missing_or_broken_file_shows_nothing_rather_than_crashing(tmp_path):
    assert whatsnew.load(tmp_path / "nope.json") == []
    (tmp_path / "bad.json").write_text("{not json")
    assert whatsnew.load(tmp_path / "bad.json") == []


@pytest.mark.skipif(not REPO_NOTES.exists(), reason="repo notes not in the build sandbox")
def test_repo_notes_are_valid():
    data = json.loads(REPO_NOTES.read_text())
    assert data and all({"version", "date"} <= e.keys() for e in data)
    for e in data:
        assert set(e) <= {"version", "date", "new", "fixed", "changed", "removed"}, e
        assert whatsnew.sections(e), f"{e['version']} has no notes"
    versions = [tuple(map(int, e["version"].split("."))) for e in data]
    assert versions == sorted(versions, reverse=True), "newest first"
