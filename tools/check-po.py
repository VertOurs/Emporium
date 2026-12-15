#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Raphaël Perrin
# SPDX-License-Identifier: BSD-3-Clause
"""Check that po/fr/emporium.po holds exactly the strings of the "emporium" domain.

The strings of Emporium itself are requested with i18nd("emporium", …) and
its variants in the QML and C++ files of discover/ and libdiscover/. There is no extraction
step (Messages.sh belongs to KDE's translation system): the French catalogue
is kept by hand and this script, run by tools/check.sh, fails when a string
is missing from it, left untranslated, or no longer used.

Usage: tools/check-po.py [--list]   (--list prints the strings found in the code)
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PO = ROOT / "po" / "fr" / "emporium.po"

STRING = r'"((?:[^"\\]|\\.)*)"'
CALL = re.compile(r'\b(x?i18nd|x?i18ndc|x?i18ndp|x?i18ndcp)\(\s*"emporium"\s*,\s*' + STRING + r'(?:\s*,\s*' + STRING + r')?')


def unescape(text: str) -> str:
    return text.replace('\\"', '"').replace("\\n", "\n").replace("\\\\", "\\")


def code_strings() -> set:
    found = set()
    files = list((ROOT / "discover").rglob("*.qml")) + list((ROOT / "discover").rglob("*.cpp"))
    files += list((ROOT / "libdiscover").rglob("*.cpp")) + list((ROOT / "libdiscover").rglob("*.h"))
    # the pages the backends bring (FlatpakRemoveData.qml)
    files += list((ROOT / "libdiscover").rglob("*.qml"))
    for path in files:
        for match in CALL.finditer(path.read_text(encoding="utf-8")):
            function, first, second = match.group(1).lstrip("x"), match.group(2), match.group(3)
            if function in ("i18ndc", "i18ndcp"):
                if second is None:
                    sys.exit(f"{path}: {function} without a message")
                found.add((unescape(first), unescape(second)))
            else:
                found.add((None, unescape(first)))
    return found


def po_strings() -> dict:
    entries = {}
    context = msgid = msgstr = None
    field = None

    def flush():
        nonlocal context, msgid, msgstr
        if msgid:
            entries[(context, msgid)] = msgstr or ""
        context = msgid = msgstr = None

    for line in PO.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            if not line:
                flush()
                field = None
            continue
        match = re.match(r'(msgctxt|msgid_plural|msgid|msgstr(?:\[\d\])?)\s+' + STRING + r'$', line)
        if match:
            field, value = match.group(1), unescape(match.group(2))
            if field == "msgctxt":
                context = value
            elif field == "msgid":
                msgid = value
            elif field.startswith("msgstr"):
                # for plurals, every form must be filled: keep the shortest
                msgstr = value if msgstr is None else min(msgstr, value, key=len)
            continue
        match = re.match(STRING + r'$', line)
        if match and field:
            value = unescape(match.group(1))
            if field == "msgctxt":
                context += value
            elif field == "msgid":
                msgid += value
            elif field.startswith("msgstr"):
                msgstr += value
    flush()
    return entries


def main() -> int:
    code = code_strings()
    if "--list" in sys.argv[1:]:
        for context, msgid in sorted(code, key=lambda item: (item[0] or "", item[1])):
            print(f"{context!r}: {msgid!r}")
        return 0
    po = po_strings()
    problems = []
    for key in sorted(code - po.keys(), key=str):
        problems.append(f"missing from {PO.relative_to(ROOT)}: context {key[0]!r}, message {key[1]!r}")
    for key in sorted(po.keys() - code, key=str):
        problems.append(f"no longer used in the code: context {key[0]!r}, message {key[1]!r}")
    for key, translation in po.items():
        if key in code and not translation:
            problems.append(f"not translated: {key[1]!r}")
    for problem in problems:
        print(problem)
    if not problems:
        print(f"{len(code)} strings of the emporium domain, all in {PO.relative_to(ROOT)}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
