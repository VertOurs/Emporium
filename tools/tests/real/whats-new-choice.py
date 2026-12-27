#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# For the scenario whats-new of tools/check-real.sh (lot 21): chooses two
# applications in the AppStream catalogues of the distribution, and writes
# them as JSON for whats-new.qml:
#   "with"     an application whose last release has a description,
#   "words"    three to eight words in a row of that description,
#   "without"  an application that has releases, none with a description.
# The first ones by identifier, so that two runs on one catalogue choose the
# same. Nothing is written about today's catalogue here: it changes.
#
# Who writes what it reads: the catalogues are written by dnf as root, from
# the repositories of the distribution, in a throw-away container. A file of
# more than 200 MB is refused; an identifier is made of letters, digits, ".",
# "_" and "-", 200 at most.
#
# Usage: whats-new-choice.py OUTPUT CATALOGUE.xml...

import json
import os
import re
import sys
import xml.etree.ElementTree as ET

MAX_SIZE = 200 * 1024 * 1024
IDENTIFIER = re.compile(r"[A-Za-z0-9._-]{1,200}")
WORDS = re.compile(r"[A-Za-z]+(?: [A-Za-z]+){2,7}")


def words_of(description):
    """A few plain words of a description, "" when there are none"""
    for element in description.iter():
        found = WORDS.search(" ".join((element.text or "").split()))
        if found and element.tag in ("p", "li"):
            return found.group(0)
    return ""


def published(release):
    stamp = release.get("timestamp") or ""
    return int(stamp) if stamp.isdigit() else 0


def main():
    if len(sys.argv) < 3:
        sys.stderr.write("usage: whats-new-choice.py OUTPUT CATALOGUE.xml...\n")
        return 2
    # By identifier; one that is there twice (release and updates) is left
    # out: the page may show either
    seen = {}
    for name in sys.argv[2:]:
        if os.path.getsize(name) > MAX_SIZE:
            sys.stderr.write(f"too big: {name}\n")
            return 1
        for component in ET.parse(name).getroot().iter("component"):
            if component.get("type") in ("desktop", "desktop-application") and component.findtext("pkgname"):
                seen.setdefault(component.findtext("id") or "", []).append(component)

    chosen = {}
    for identifier, components in sorted(seen.items()):
        if len(components) != 1 or not IDENTIFIER.fullmatch(identifier):
            continue
        releases = components[0].findall("releases/release")
        texts = [release.find("description") for release in releases]
        if not releases:
            continue
        if all(text is None for text in texts):
            chosen.setdefault("without", identifier)
        elif "with" not in chosen and texts[0] is not None:
            # The first release must be the last one published, whatever the order AppStream keeps
            dates = [published(release) for release in releases]
            words = words_of(texts[0])
            if words and dates[0] == max(dates) and dates.count(dates[0]) == 1:
                chosen["with"] = identifier
                chosen["words"] = words
    print(json.dumps(chosen))
    if len(chosen) != 3:
        return 1
    with open(sys.argv[1], "w", encoding="utf-8") as file:
        json.dump(chosen, file)
    return 0


if __name__ == "__main__":
    sys.exit(main())
