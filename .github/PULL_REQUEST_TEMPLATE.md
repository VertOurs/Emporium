## What and why

## How it was checked

Command, backend and starting state (rule 2 of `CLAUDE.md`), or "not
verified":

## Checks

- [ ] `tools/check.sh` passes, run as an unprivileged user (Mageia 10 or a `mageia:10` container); `--screenshots` when the interface changed on purpose
- [ ] An interaction added or fixed has a keyboard path in `tools/tests/interactions.qml`
- [ ] A defect found in an acceptance test has an automatic test that failed before the fix, named here (rule 19 of `CLAUDE.md`)
- [ ] New strings: reused from `po/*/plasma-discover.po` or `po/*/libdiscover.po` when they exist, otherwise in the `emporium` domain and in `po/fr/emporium.po`
- [ ] A modified or copied upstream file is in "Moving to a newer Discover" of `docs/internal/STATE.md`, and a KDE file of `libdiscover` only gets a one-line call
- [ ] A new host the program contacts is listed in `docs/PRIVACY.md`
- [ ] `CHANGELOG.md` (`[Unreleased]`) and `docs/internal/STATE.md` are updated
- [ ] Versions, package names and commands were checked against their official source
- [ ] The title follows Conventional Commits (it becomes the squash commit)
