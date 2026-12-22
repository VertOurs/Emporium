#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
"""Check that po/fr/emporium.po holds exactly the strings of the "emporium" domain.

The strings of Emporium itself are requested with i18nd("emporium", …) and
its variants in the QML and C++ files of discover/ and libdiscover/. There is no extraction
step (Messages.sh belongs to KDE's translation system): the French catalogue
is kept by hand and this script, run by tools/check.sh, fails when a string
is missing from it, left untranslated, or no longer used.

It also checks two things that came back more than once (V1 audit,
V1-UI-09 and V1-UI-10):

- French typography, as in the catalogues of KDE shipped next to this one
  (po/fr/plasma-discover.po, po/fr/libdiscover.po): the space before ":",
  ";", "!", "?" and "»", and the one after "«", is a no-break space
  (U+00A0), never a plain one, so that a line never starts with a colon;
- rule 11 of CLAUDE.md: a string that a Souk*.qml file asks from a
  catalogue of KDE (i18n(), i18nc()… for plasma-discover; i18nd("libdiscover",
  …)) exists there with that context. A string that does not exist in the
  catalogue is shown in English in every language ("Refresh" on the page
  of the shortcuts, asked from plasma-discover while it is in libdiscover).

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


# The strings the Souk*.qml files ask from a catalogue of KDE: i18n("…"),
# i18nc("context", "…"), i18np, i18ncp (the domain of the program,
# plasma-discover), and the same with a "d" and the name of the domain.
KDE_DOMAINS = {"plasma-discover": ROOT / "po" / "fr" / "plasma-discover.po", "libdiscover": ROOT / "po" / "fr" / "libdiscover.po"}
KDE_CALL = re.compile(r'\b(x?i18n(?:d?)(?:c?)(?:p?))\(\s*' + STRING + r'(?:\s*,\s*' + STRING + r')?(?:\s*,\s*' + STRING + r')?')


def kde_strings() -> list:
    """(file, domain, context, message) for each string asked from a catalogue of KDE."""
    found = []
    for path in sorted((ROOT / "discover" / "qml").glob("Souk*.qml")):
        for match in KDE_CALL.finditer(path.read_text(encoding="utf-8")):
            function = match.group(1).lstrip("x")
            arguments = [unescape(group) for group in match.groups()[1:] if group is not None]
            domain = "plasma-discover"
            if "d" in function[4:]:
                domain = arguments.pop(0) if arguments else ""
            context = None
            if "c" in function[4:]:
                context = arguments.pop(0) if arguments else None
            if not arguments:
                sys.exit(f"{path}: {function} without a message")
            found.append((path.name, domain, context, arguments[0]))
    return found


# A plain space where French wants a no-break one
PLAIN_SPACE = re.compile(r"(?: [:;!?»])|(?:« )")


def po_strings(po_file: Path = PO, every_form: bool = False) -> dict:
    entries = {}
    context = msgid = msgstr = None
    field = None

    forms = []

    def flush():
        nonlocal context, msgid, msgstr, forms
        if msgid:
            entries[(context, msgid)] = "\n".join(forms) if every_form else (msgstr or "")
        context = msgid = msgstr = None
        forms = []

    for line in po_file.read_text(encoding="utf-8").splitlines():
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
                forms.append(value)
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
                forms[-1] += value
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
    for key, translation in po_strings(every_form=True).items():
        for match in PLAIN_SPACE.finditer(translation):
            start = max(0, match.start() - 20)
            problems.append(
                f"a plain space where French wants a no-break space (U+00A0), in the translation of {key[1]!r}: "
                f"…{translation[start:match.end() + 5]!r}"
            )
    kde = kde_strings()
    catalogues = {domain: po_strings(path) for domain, path in KDE_DOMAINS.items()}
    for file, domain, context, message in kde:
        if domain in catalogues and (context, message) not in catalogues[domain]:
            elsewhere = [other for other, entries in catalogues.items() if other != domain and (context, message) in entries]
            hint = f" (it is in {elsewhere[0]}: ask it with i18nd)" if elsewhere else ""
            problems.append(
                f"{file}: the string {message!r} (context {context!r}) is asked from the catalogue {domain}, which does not have it{hint}: "
                "reuse a string of KDE verbatim, or use the emporium domain (rule 11)"
            )
    for problem in problems:
        print(problem)
    if not problems:
        print(f"{len(code)} strings of the emporium domain, all in {PO.relative_to(ROOT)}")
        checked = sum(1 for entry in kde if entry[1] in catalogues)
        print(f"{checked} strings asked from the catalogues of KDE by the Souk*.qml files, all there")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
