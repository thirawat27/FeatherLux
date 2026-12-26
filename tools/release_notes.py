"""Prints the section of CHANGELOG.md that belongs to a version, and fails when there is none.

Run:  python tools/release_notes.py v1.0.0
"""
import re
import sys
from pathlib import Path

version = sys.argv[1].removeprefix("v")
text = (Path(__file__).resolve().parent.parent / "CHANGELOG.md").read_text(encoding="utf-8")
section = re.search(rf"(?ms)^## {re.escape(version)}(?: .*)?\n(.*?)(?=^## |\Z)", text)
if not section or not section[1].strip():
    raise SystemExit(f"CHANGELOG.md has no text under '## {version}'")
sys.stdout.reconfigure(encoding="utf-8")
print(section[1].strip())
