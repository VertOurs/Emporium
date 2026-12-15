#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Raphaël Perrin
# SPDX-License-Identifier: BSD-3-Clause
#
# What every job of .github/workflows/ci.yml does first in its mageia:10
# container, as root: the build dependencies, the packages given as
# arguments, the English locale, and an unprivileged user, "ci", who owns
# the tree.
#
# Usage: tools/ci-setup.sh [PACKAGE...]

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

[ "$(id -u)" = 0 ] || { echo "tools/ci-setup.sh is for the root user of a CI container" >&2; exit 2; }
[ -e /.dockerenv ] || [ -e /run/.containerenv ] || { echo "tools/ci-setup.sh: this is not a container" >&2; exit 2; }

# dnf, never urpmi (owner's rule of 2026-12-12)
"$ROOT/tools/build-mageia.sh" deps
if [ "$#" -gt 0 ]; then
    dnf install -y "$@"
fi

# The image ships the locales package without its files, and Qt wants a UTF-8
# locale ("Test bench" in docs/internal/STATE.md). English: the keyboard
# paths are written for the English interface.
dnf upgrade -y locales locales-en
dnf reinstall -y locales locales-en
locale -a | grep -i -E '^en_US\.utf-?8$'

# As root, the keyboard paths that use a shortcut fail ("Test bench" in
# docs/internal/STATE.md).
id ci > /dev/null 2>&1 || useradd --create-home ci
chown -R ci: "$ROOT"
