---
name: Bug report
about: Something in Emporium does not work as expected
labels: bug
---

**What happened, and what did you expect?**

**Steps to reproduce**

1.
2.

**System**

- Distribution and version (`cat /etc/os-release`):
- Version of the package (`rpm -q emporium`):
- Only for a development build, without the package: the commit (`git rev-parse --short HEAD` in your clone):
- Source of the application, if one is involved (Mageia package or Flatpak):
- `rpm -q libdnf5-plugin-appstream`:
- Does the Discover of Mageia show the same problem? (yes, no, not tried):

**Log**

Paste the output of `QT_FORCE_STDERR_LOGGING=1 emporium` (for a development
build: `QT_FORCE_STDERR_LOGGING=1 tools/build-mageia.sh run`) while you
reproduce the problem. It may hold paths of your home directory:
remove anything you do not want to share.
