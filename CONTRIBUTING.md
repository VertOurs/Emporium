<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Contributing to Emporium

This file is the home of the repository conventions: scope, setup, checks,
commits, branches, versions and releases. The working rules of the code
(evidence, upstream files, translations, keyboard paths, privacy) are the
numbered rules of [`CLAUDE.md`](CLAUDE.md); they apply to every
contributor, human or agent. The state of the work is in
[`docs/internal/STATE.md`](docs/internal/STATE.md).

## Scope

Emporium is a new interface on top of the engine of KDE Discover, for
Mageia 10 with Plasma 6.5.

- In scope: the interface (the `Souk*.qml` files), the integration with
  Mageia (PackageKit with dnf5, the repositories of Mageia, Flatpak), and
  the changes to the engine that Mageia needs.
- Changes to the engine stay small: as little C++ as possible (rule 14), and
  no new logic in a KDE file of `libdiscover` (rule 17): the logic goes into
  a new file, and the KDE file only gets a one-line call.
- Out of scope for now: other distributions (not tested), the backends
  Mageia does not use (snap, apt), usage statistics.
- A bug that KDE Discover has too belongs to KDE first:
  <https://bugs.kde.org/enter_bug.cgi?format=guided&product=Discover>.

Open an issue before a large change, so that it can be discussed first.

## Relationship with KDE Discover

- `master` and `Plasma/6.5` are the names of KDE's branches (rule 16). This
  repository has neither: the code of KDE comes in through the tags of its
  releases.
- The tags `v5.*` and `v6.*` are those releases of Discover. Emporium's
  own tags use another prefix (see "Versions").
- Moving to a newer Discover follows "Moving to a newer Discover" in
  `docs/internal/STATE.md`. Every upstream file that Emporium modifies or
  copies is listed there (rule 9); `tools/check.sh` fails when a modified
  one is missing.

## Development setup

On Mageia 10:

```sh
git clone https://github.com/VertOurs/Emporium.git
cd Emporium
tools/build-mageia.sh deps    # once, asks for a password (sudo, or the one of root)
systemctl restart packagekit  # once, as root, after the line above
tools/build-mageia.sh build   # configure, build, install into build-mageia/prefix
tools/build-mageia.sh run     # start Emporium
```

Without a Mageia machine, the checks run in a `mageia:10` container: how
to set it up is under "Test bench" in `docs/internal/STATE.md`. Anything
that depends on timing (first start, empty cache, refresh) is checked with
the real PackageKit in that container, not with the test backend (rule 5).

## Checks before a pull request

```sh
tools/check.sh                # as an unprivileged user, not as root
tools/check.sh --screenshots  # instead, when the interface changed on purpose
```

`tools/check.sh` checks the copyright lines (`tools/check-copyright.sh`),
builds into `build-check/`, runs qmllint, the unit tests,
a headless start of every page, the keyboard paths of
`tools/tests/interactions.qml` and the identity checks; its header lists
every step. As root, the keyboard paths that use a shortcut fail (see
"Test bench" in `docs/internal/STATE.md`).

The C++ files Emporium adds (not the files of KDE) follow the KDE style and
are free of compiler warnings and of clang-tidy findings (`.clang-tidy`):
`tools/check-cpp.sh`, after `tools/check.sh` (Mageia: `dnf install clang
clang-tools-extra`). To format a file: `clang-format
--style=file:/usr/share/ECM/kde-modules/clang-format.cmake -i <file>`. A
`NOLINT` comment or a check turned off in `.clang-tidy` says why.

A change to C++ code is also run with the address and undefined behaviour
sanitizers: `tools/check.sh --sanitizers` builds into `build-asan/` (Mageia:
`dnf install libasan-devel libubsan-devel`) and stops at the first report;
`EMPORIUM_BUILD_DIR=build-asan tools/check-real.sh` plays the real scenarios
on that build. A report in a file of Emporium is fixed; a report in a file
of KDE or of a library may be listed in `tools/sanitizers/*.supp`, with its
reason.

New C++ code comes with a test that runs it: the line coverage of the C++
files Emporium adds is measured (`tools/check.sh --coverage`, then
`EMPORIUM_BUILD_DIR=build-cov tools/check-real.sh` in a throw-away
container, then `tools/coverage.sh`; gcovr from
`.github/requirements-ci.txt`) and must not go below
`tools/coverage-baseline.txt`. That reference only goes up
(`tools/coverage.sh --update-baseline`); the CI refuses a lower one than on
`Main`.

A change to the PackageKit or Flatpak code, or to a page that talks to them,
is also checked on the real backends, in a throw-away `mageia:10` container
only (it installs and removes packages): `tools/check-real.sh`, as root,
after `tools/check.sh`. `docs/TESTING.md` lists its scenarios.

A change to the RPM package (`packaging/rpm/`, what CMake installs and
where, `EmporiumPrefix.cmake`, `libdiscover/EmporiumPrefix.h`) is checked on
the package itself, in a throw-away `mageia:10` container only (it installs
and removes packages), as root:

```sh
tools/build-rpm.sh   # the packages, from the current commit; needs rpm-build
tools/check-rpm.sh   # builds them, then installs, starts and removes them
```

`tools/build-rpm.sh` makes the packages from `HEAD` (`git archive`): commit
first. Their release says which commit that is: `1` when `HEAD` is the tag
`emporium-v<version>`, otherwise `0.<date of the commit, UTC>.git<short
sha>`, which is always below `1` and grows from one commit to the next. So
`dnf install <file>` of a newer build replaces an older one, and the build
of the tag replaces them all. To go back to an older build: `dnf downgrade
<file>` (measured with dnf 5.4 of Mageia 10: `dnf install <file>` of an
older build also goes back to it, as a downgrade); to install the same
build again: `dnf reinstall <file>`. The
script deletes the `BUILD`, `BUILDROOT`, `RPMS` and `SOURCES` of the
directory it works in (`build-rpm/`, or `EMPORIUM_RPM_DIR`), and therefore
refuses a directory that is not empty and that it did not make: never point
it at `~/rpmbuild`. `tools/check-rpm.sh` installs `emporium` with dnf next to the package
`discover` of Mageia and checks that nothing of Discover changed (`rpm -V
discover`, its links, its plugins), that the installed program finds its own
parts and shows Explore in French, that the optional package
`emporium-polkit-keep` writes nothing to `/etc`, and that nothing is left
after `dnf remove`. The files of the package that are outside
`/usr/lib64/emporium` are a closed list in that script; a message of
rpmlint is kept only with its reason, in the same script.

The lint of the continuous integration can be run locally with the
versions it pins:

```sh
python3 -m venv .venv
.venv/bin/pip install -r .github/requirements-ci.txt
.venv/bin/shellcheck tools/*.sh
git diff -z --name-only --no-renames --diff-filter=A v6.5.6 HEAD \
  | xargs -0 .venv/bin/reuse lint-file
```

The REUSE check covers the files Emporium adds since the upstream tag
(`v6.5.6`, the default of `EMPORIUM_UPSTREAM_BASE` in `tools/check.sh`):
many files inherited from KDE Discover carry no licence line, so
`reuse lint` on the whole tree fails.

A defect found in an acceptance test is first written as an automatic test
that fails (a unit test, a keyboard path or a scenario of
`tools/tests/real/`), then fixed; the pull request names that test (rule
19). The continuous integration of the pull request must be green before
the owner merges (rule 1).

The continuous integration (`.github/workflows/ci.yml`) runs on every pull
request, on `Main`, and on the tags `emporium-v*`:

| Job | What it runs |
|---|---|
| `lint` | `reuse lint-file` on the added files, `shellcheck tools/*.sh` |
| `check` | `tools/check.sh --screenshots` in a `mageia:10` container, as an unprivileged user, with the test backend; `tools/screenshot-report.sh`: an HTML report of the screenshots that differ from the ones of `Main`, as an artifact linked in the summary of the job (it fails nothing); then `tools/check-cpp.sh` on that build: clang-format, compiler warnings and clang-tidy on the C++ files Emporium adds |
| `real` | `tools/check-real.sh` in the same container image, on the build of `check`: the scenarios of `docs/TESTING.md` ("Scripts on the real backends") on the real PackageKit and Flatpak |
| `vm` | `tools/check-real.sh --vm` on the build of `check`, next to `real`: the scenarios of the owner's VM (`tools/tests/vm/`), a polkit rule in place of the password window |
| `sanitizers` | a second build with the address and undefined behaviour sanitizers (`tools/check.sh --sanitizers`), then `tools/check-real.sh` on it: a report fails the job. The detection of leaks is off for now |
| `coverage` | a third build that counts the lines that run (`tools/check.sh --coverage`), `tools/check-real.sh` on it, then `tools/coverage.sh`: the line coverage of the C++ files Emporium adds must not be below `tools/coverage-baseline.txt`, a number that only goes up. The summary of the job has the table. The QML is not measured |
| `rpm` | `tools/check-rpm.sh` in the same container image: the RPM package built from the commit (`tools/build-rpm.sh`, a fourth compilation), installed with dnf next to the package `discover`, started next to Discover, removed |
| `test` | passes only when every job above passed: the one check for the ruleset of `Main` to require |

What a person still looks at, before a version, is listed in
`docs/TESTING.md` ("The acceptance test in a VM").

## Commits

[Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/),
in English.

```text
<type>(<optional scope>): <imperative description>

<optional body: the why, not the what; the command that proves it>
```

| Type | Use for |
|---|---|
| `feat` | a user-visible feature |
| `fix` | a bug fix |
| `refactor` | a behaviour-preserving rewrite |
| `test` | adding or fixing tests (`tools/tests/`, unit tests) |
| `docs` | documentation only |
| `build` | CMake, packaging, dependencies |
| `ci` | continuous integration |
| `i18n` | translatable strings and catalogues |
| `chore` | misc work with no effect on the program |
| `release` | the version bump and its CHANGELOG entry, nothing else |

- Imperative present, no leading capital, no trailing period, at most 72
  characters in the description.
- One intent per commit.
- The body says why, and which command (with backend and starting state)
  proves the change works, or says "not verified" (rule 2).
- Scopes in use: `ui`, `sources`, `packagekit`, `flatpak`, `updates`,
  `i18n`, `branding` for the program; `readme`, `changelog`, `state`,
  `review`, `CLAUDE.md` for the documents of those names.

## Branches and merging

- One branch per task, prefixed with the commit type: `feat/`, `fix/`,
  `refactor/`, `build/`, `ci/`, `docs/`, `test/`, `chore/`, `release/`.
  The sessions of the AI agent use `claude/<name>` branches; the same rules
  apply to them.
- Merge into `Main` through a pull request, never by a direct push.
- Squash merge only, one commit per pull request: the title of the pull
  request becomes the commit message, so it follows Conventional Commits.
  Merge commits and rebase merges are disabled in the repository settings,
  and the ruleset `default-branch` of `Main` requires a pull request, a
  linear history and signed commits (GitHub signs the squash commit).
- One exception: a pull request that brings a newer Discover tag of the
  same stable line (`git merge <tag>`, step 1a of "Moving to a newer
  Discover") must keep the tag in the history of `Main`, or the next
  upstream merge replays all of its commits. It needs a merge commit, so
  for that merge only: allow merge commits (Settings, General, Pull
  Requests), and in the ruleset allow the "Merge" method and turn off
  "Require linear history"; merge, then restore both. This exception has
  not been used yet.
- The branch is deleted after the merge (automatic).

## Versions

- Emporium has a version number of its own, separate from the one of
  Discover: `EMPORIUM_VERSION` in `EmporiumVersion.cmake`. The Discover it
  is based on is named next to it ("based on KDE Discover 6.5.6").
- [Semantic Versioning](https://semver.org/spec/v2.0.0.html): `fix` alone
  is a patch, `feat` a minor version, a break (a setting or file that
  moves without migration, a command line option that goes away) a major
  version. `1.0.0` is the V1 of `ROADMAP.md`.
- Tags: `emporium-v<version>`, for example `emporium-v1.0.0`. The prefix
  never collides with the `v5.*` and `v6.*` tags, which are KDE's, and
  `git tag -l 'emporium-v*'` lists only Emporium's.
- A version is a tag alone, without a GitHub Release page, as long as
  nothing is announced: the project is announced at the end of its second
  version (`ROADMAP.md`).
- On `Main`, `EMPORIUM_VERSION` is the version being prepared: it is raised
  right after each tag (step 5 of "Releases").

The version is written in twelve places. "Nothing" in the table means that
only the person who prepares the version checks the place (`git grep -n -F
'<old version>'` finds them).

| # | Place | What checks it |
|---|---|---|
| 1 | `EmporiumVersion.cmake`: `EMPORIUM_VERSION` | the reference: the About page and `--version` read it, the lines below are compared with it |
| 2 | `packaging/rpm/emporium.spec`: `Version:` | `tools/check.sh`, and `tools/build-rpm.sh`, which refuses to build |
| 3 | `packaging/rpm/emporium.spec`: an entry of `%changelog` for the version | `tools/check.sh` |
| 4 | `CHANGELOG.md`: the title `## [<version>] - <date>` | `tools/check.sh`, through the next line: the metainfo is made from these titles. That the version has its title: nothing, on purpose (`Main` has none between two versions) |
| 5 | `discover/io.github.vertours.Emporium.metainfo.xml`: one `<release>` per version | `tools/sync-upstream-l10n.py` writes it; `tools/check.sh` runs it with `--check`, then `appstreamcli validate` |
| 6 | the tag `emporium-v<version>` | `tools/build-rpm.sh` gives the release `1` only to the tag of the version of the tree; `tools/check-rpm.sh` checks it on the package |
| 7 | `CHANGELOG.md`: the two links at the bottom | nothing |
| 8 | `README.md`: the status, and "Install" (the tag to build, the names of the packages) | nothing |
| 9 | `SECURITY.md`: the supported version | nothing |
| 10 | `ROADMAP.md`: "Où on en est" | nothing |
| 11 | `docs/screenshots/about-light.png` and `about-dark.png` | `tools/check.sh --screenshots` renders them; the report of the CI shows a difference |
| 12 | `docs/internal/STATE.md`: "Identity" | nothing |

Places 1, 2 and 3 are the only ones raised right after a tag. The others
describe a version that exists: they change when it is prepared.

## Releases

Run once, for 1.0.0 (`docs/internal/STATE.md`, "Lot 18" and "Version 1.0.1
in preparation"). The tag `emporium-v1.0.0` was pushed on 23 Dec. 2026, on
`ff15a5e`, the squash commit of pull request 25. The CI of the tag (run
51436855649, started at 20:59 UTC): the job `rpm` passed (21:07 UTC); the
other jobs were still in progress at 21:23 UTC, when this was written.

1. On `Main`: the check `test` is green, and the last run of
   `tools/vm-acceptance.sh` in the VM of the owner passed
   (`docs/TESTING.md`).
2. On a branch: write the section of the version in `CHANGELOG.md`, with
   one date, the one of the day in UTC, for that title and for the entry of
   `%changelog`; an empty `[Unreleased]` stays above it. Go through the
   table above, run `tools/sync-upstream-l10n.py`, then
   `tools/check.sh --screenshots`. Open a pull request.
3. The owner merges it (squash) and waits for `test` on `Main`.
4. The owner tags the squash commit, in a clone of the repository:

   ```sh
   git fetch origin
   git log -1 origin/Main        # the squash commit of step 3, nothing newer
   git tag emporium-v1.0.0 origin/Main
   git push origin emporium-v1.0.0
   ```

   A plain tag, without `-a`: it holds nothing but the commit, so it
   records no name and no address. The CI runs on the tag
   (`.github/workflows/ci.yml`) and its job `rpm` builds and checks the
   package with the release `1`. The ruleset of the repository protects the
   default branch only, no tag (read on 23 Dec. 2026: `gh api
   repos/VertOurs/Emporium/rulesets`): the push needs no change of settings.
   A tag that was pushed is never moved: a mistake is a new version.
5. Right after, in a pull request of its own, raise the version (places 1, 2
   and 3) to the next patch, `1.0.1` after `1.0.0`; it becomes `1.1.0` if a
   `feat` comes before the next tag. Without it, a build of `Main` would be
   `1.0.0-0.<date>.git<sha>`, which dnf takes for older than the `1.0.0-1` of
   the tag, and would not install as an update:

   ```sh
   git switch -c chore/version-1.0.1 origin/Main
   sed -i 's/^set(EMPORIUM_VERSION "1\.0\.0")$/set(EMPORIUM_VERSION "1.0.1")/' EmporiumVersion.cmake
   sed -i 's/^\(Version: *\)1\.0\.0$/\11.0.1/' packaging/rpm/emporium.spec
   sed -i "s/^%changelog\$/&\n* $(LC_ALL=C date -u '+%a %b %d %Y') VertOurs <VertOurs@users.noreply.github.com> 1.0.1-1.mga10\n- In preparation (Main after emporium-v1.0.0)\n/" packaging/rpm/emporium.spec
   git diff                      # the two versions and one entry of %changelog
   git commit -a -m "chore(release): prepare Emporium 1.0.1"
   git push -u origin chore/version-1.0.1
   ```

   The entry of `%changelog` gets its real date and text when the version is
   prepared (step 2).

## Translations

Before adding a string, look for it in `po/*/plasma-discover.po` and
`po/*/libdiscover.po`: if it exists, reuse it verbatim with `i18n()`, so it
keeps its translations. A new string uses the `emporium` domain and goes
into `po/fr/emporium.po` (rule 11). `tools/check.sh` checks the catalogue
(`tools/check-po.py`, `msgfmt --check`). French texts never contain an em
dash (rule 15).

## License

Contributions are licensed under the licence of the file they change. A
new file carries `SPDX-FileCopyrightText` and `SPDX-License-Identifier`
lines, with the licence of the files around it: `LGPL-2.0-or-later` for
the QML of the interface, `GPL-2.0-only OR GPL-3.0-only OR
LicenseRef-KDE-Accepted-GPL` for C++, `BSD-3-Clause` for the scripts of
`tools/` and the `.spec` of the package, `CC0-1.0` for short documents. Code
copied from KDE keeps its licence and copyright lines and names its source file
and tag (rule 9).
See [`COPYING`](COPYING).

The copyright lines that Emporium writes name VertOurs, and only that
name; `tools/check-copyright.sh` checks it.
