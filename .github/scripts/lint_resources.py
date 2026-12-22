#!/usr/bin/env python3
"""CI lint: levels.json and the string catalogs parse, no catalog is missing or has lost most of its keys,
and every key has non-empty text in all four languages."""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANGS = ("zh-Hans", "en", "ja", "ko")
LEVELS = ROOT / "Packages/FoldCore/Sources/FoldCore/Resources/levels.json"
# The catalogs the app needs, with a floor for their keys (2026-12: 649, 390, 2). Raise it as they grow.
CATALOGS = {"Localizable": 500, "Levels": 300, "InfoPlist": 2}
errors = []


def load(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        errors.append(f"{path.relative_to(ROOT)}: {e}")
        return None


def values(node):
    """Every text under a localization, plural and device variations included."""
    if isinstance(node, dict):
        for key, child in node.items():
            if key == "stringUnit":
                yield child.get("value", "")
            else:
                yield from values(child)


load(LEVELS)
catalogs = sorted({ROOT / f"App/Resources/{name}.xcstrings" for name in CATALOGS} | set((ROOT / "App/Resources").glob("*.xcstrings")))
count = 0
for path in catalogs:
    strings = (load(path) or {}).get("strings") or {}
    if len(strings) < CATALOGS.get(path.stem, 1):
        errors.append(f"{path.relative_to(ROOT)}: {len(strings)} keys, expected at least {CATALOGS.get(path.stem, 1)}")
    for key, entry in strings.items():
        count += 1
        for lang in LANGS:
            texts = list(values(entry.get("localizations", {}).get(lang, {})))
            if not texts or not all(t.strip() for t in texts):
                errors.append(f"{path.relative_to(ROOT)}: {key!r} has no {lang} text")

for e in errors:
    print(f"::error::{e}")
print(f"{len(catalogs)} catalogs, {count} keys, {len(errors)} errors")
sys.exit(bool(errors))
