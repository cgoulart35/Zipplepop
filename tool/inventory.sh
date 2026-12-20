#!/usr/bin/env bash
# Prints what every toy, look and background sound already does, straight from
# the code. Compare new ideas with this, not with the names alone.
#
# Usage: tool/inventory.sh [word to search for]
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - "${1:-}" << 'PY'
import re
import sys
from pathlib import Path

word, rows = sys.argv[1].lower(), []
catalog = Path("lib/toys/catalog.dart").read_text()
hints = {}
for file in Path("lib/toys").glob("*.dart"):
    text = file.read_text()
    hint = re.search(r"semanticLabel\s*=>\s*((?:\s*(?:'(?:[^'\\]|\\.)*'|\"[^\"]*\"))+)", text)
    made = re.search(r"class (\w+) extends StatefulWidget", text)
    if hint and made:
        hints[made[1]] = re.sub(r"\\'", "'", "".join(
            a or b for a, b in re.findall(r"'((?:[^'\\]|\\.)*)'|\"([^\"]*)\"", hint[1])))
for title, line, made in re.findall(
        r"\w+\(\s*'([^']+)',\s*'([^']+)',\s*Icons\.\w+,\s*(\w+)\.new", catalog):
    rows.append(("Toy", title, f"{line}. {hints.get(made, '')}"))
sounds = Path("tool/make_sounds.py").read_text()
looks = Path("lib/core/look.dart").read_text()
for name, title, blurb in re.findall(
        r"  (\w+)\(\s*title: '([^']+)',\s*blurb: '([^']+)'", looks):
    pack = re.search(rf'def {name}\(\):\n    """(.+?)"""(.+?)(?=\ndef |\n# How loud)', sounds, re.S)
    notes = " ".join(re.findall(r"# (.+)", pack[2]) + ["Made of:"] + re.findall(
        r"def (\w+)", pack[2])).replace(" sample", "") if pack else ""
    rows.append(("Look", title, f"{blurb}. Sounds: {pack[1] if pack else '?'} {notes}"))
settings = Path("lib/core/settings.dart").read_text()
for title in re.findall(r"^  \w+\('([^']+)'\)[,;]", settings.split("enum Hum")[1].split("const Hum")[0], re.M):
    rows.append(("Background", title, ""))
for kind, title, about in rows:
    if word in f"{title} {about}".lower():
        print(f"{kind:10} {title:18} {about}")
if not word:
    print(", ".join(f"{sum(r[0] == k for r in rows)} {k.lower()}s" for k in ("Toy", "Look", "Background")))
PY
