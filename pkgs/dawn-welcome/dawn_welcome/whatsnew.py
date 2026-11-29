"""Release notes for the What's New window, read from share/dawn/whatsnew.json."""
import json
from datetime import date

SECTIONS = [("new", "New"), ("fixed", "Fixed"), ("changed", "Changed"), ("removed", "Removed")]
DEFAULT_PATH = "@notes@"  # replaced with share/dawn/whatsnew.json at build time


def sections(entry):
    return [{"key": k, "title": t, "items": list(entry[k])} for k, t in SECTIONS if entry.get(k)]


def nice_date(iso):
    try:
        d = date.fromisoformat(iso)
    except (TypeError, ValueError):
        return iso
    return f"{d.day} {d.strftime('%B')} {d.year}"


def _key(entry):
    try:
        return tuple(int(p) for p in str(entry["version"]).split("."))
    except ValueError:
        return ()


def load(path=DEFAULT_PATH):
    try:
        with open(path) as f:
            data = json.load(f)
    except (OSError, ValueError):
        return []
    if not isinstance(data, list):
        return []
    out = []
    for e in sorted((e for e in data if isinstance(e, dict) and "version" in e), key=_key, reverse=True):
        out.append({"version": str(e["version"]), "dateText": nice_date(e.get("date", "")),
                    "sections": sections(e)})
    return out
