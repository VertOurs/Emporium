<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Changelog

What each version of Emporium changes for the person who installs it. Each
line was checked by `tools/check.sh`, by `tools/check-real.sh`, or by the run
named in `docs/internal/STATE.md`; a line that was not says so. The history of
the work, lot by lot, is in git and in that file. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

Emporium is now based on KDE Discover 6.6.7 (1.0.0: 6.5.6). It needs Qt 6.10
and KDE Frameworks 6.22, which Mageia 10 has.

### Added

- Explore has a category "Fonts", from KDE.

### Changed

- While Emporium looks for updates, the Updates page says "Fetching
  updates…" with a sign that turns, and "Refresh" cannot be pressed again
  until the search ends. With the packages of Mageia alone it used to keep its
  last state, "Up to date" for example.
- In the lists of applications, the order "Rating" is now called
  "Popularity".
- "See More", on Explore, has its arrow on the side it points to.
- The stars of an application are the average of its ratings, no longer a
  value lowered when there are few of them (reviews are off by default; not
  verified on screen).
- In a dialog, Return and Enter press the button that has the keyboard focus,
  as Space does: "Close", "Cancel" (which cancels), "Add", "OK", "See Technical
  Details". The page of the keyboard shortcuts has a group "In Dialogs".
- When a dialog closes, the keyboard focus goes back to what opened it, with
  its frame when the keyboard is in use. After the licenses or the question
  about where to install, Tab used to go on from the search field.
- The Installed page is called as its tab, in its title and in the search
  field: "Installées" in French, where the title said "Installé(s)".
- The search field says "Search…" when the text that names the page does not
  fit in it ("Rechercher dans « Installées »…" was cut); a screen reader still
  gets the long text.
- A list of applications that opens after a click chooses no row. The first
  press of Down chooses the first one, and the row that is chosen stays
  tinted. With the keyboard in use the first row is chosen at once, as before.
- The texts that come second (the summary of a card, the version and the
  size on the Installed page, the sentence under a switch, a button of the
  Sources page or in a dialog) are the colour of the text at 75 %, no longer
  the grey of what is off: 5.9 to 1 at least in Breeze Light, where they had
  3.4 to 4.2 (computed). The sentence under the switch of a plain source and
  under a choice of Preferences is drawn by Kirigami Addons and keeps its grey.
- The kind of a license (free software or not) is said by an icon and its
  colour, on the License tile and in front of each license of its dialog;
  the names are in the colour of the text (they were green, orange or red).
- French: "sur la page de l'application", "Cliquez pour continuer.",
  "active et désactive", "Toujours activé.", "Logiciels 32 bits non libres et
  codecs".
- `emporium --mode search` no longer has a search field of its own in the
  title of its page on a narrow window: the one of the header is the only one,
  as on every other page.

### Fixed

- The Updates page opens at once while the package lists are downloaded, by
  Emporium or by another program. The window used to freeze until the end of
  the download (37 to 43 seconds with a repository that takes 40).
- The Updates page never says "Up to date" before the first search for updates
  after the start is over.
- The window "Update Issue" with "Did not receive a reply" no longer opens when
  a repository is changed right after the package lists were refreshed.
- "What's New", on the page of an application, shows what the publisher says of
  the last version. The section never showed, as in Discover. Long notes are
  folded, with a "See More" button; without notes there is no section.
- The warning about the Tainted and Nonfree repositories that urpmi uses and
  that are off for Emporium stays on screen until they are on for both. It
  went away with the first refresh, about four seconds after the start.
- The search for updates ends after 15 minutes at the latest when PackageKit no
  longer answers: the Updates page says "Could not check for updates", keeps
  the list it had, and "Refresh" works again. It used to turn for ever, and
  the other pages waited with it.
- After a check for updates that failed, for instance without network, "Refresh"
  downloads the package lists again at once. It downloaded nothing for five
  minutes, nor did a new start within the hour.
- Two requests made while PackageKit is busy no longer cancel each other: the
  last one counts, and "Refresh" is not replaced by the hourly check.
- The question "Proceed / Cancel" that a task asks (a removal that takes
  other packages away, a signature key that is missing) can be answered with
  the keyboard: it opens with the focus on "Cancel", Tab reaches "Proceed", and
  Escape cancels. The focus used to stay on the page behind it.
- The sheets that show an error of the distribution or of an update take the
  keyboard too (Escape closes them), and the link of the first one names the
  distribution: it had no text.
- "Add Source…": an address that cannot be used (a word, a file that does not
  exist) no longer closes the dialog. It stays open with the text, and a
  sentence under the field says what to type. It used to close without a word,
  or an error window opened later, or the page said "Adding…" for three
  minutes.
- The Installed page no longer shows its first row as chosen when it opens in
  a window of the default width.
- The icons of the fonts, black on a transparent background, have a light
  plate behind them in a dark colour scheme: on the Installed page, the cards,
  the lists, the page of the font and the Updates page.
- The button of the menu is a button that opens a menu for a screen reader, no
  longer a box to tick (not verified with a screen reader).
- A question that a source asks (removing a Flatpak repository whose
  applications are installed) is asked once. When the Preferences page had been
  opened before, two sheets asked it, one over the other, and the answer to the
  first one left the second.
- With an icon theme that has no symbolic icon for a category (Adwaita has six
  of the twelve), the tile of Explore shows the icon of the theme in its own
  colours. It was a plain disc or square in the colour of the tile.
- With Flatpak alone and no repository, the progress of the search for updates
  reaches 100 % (it stayed at 0). With the packages of Mageia next to Flatpak
  nothing changes on screen.

## [1.0.0] - 2026-12-23

The first version. Emporium is a software center for Mageia 10 with Plasma
6: a new interface on the engine of KDE Discover. Everything below compares
it with KDE Discover 6.5.6, the version it is based on.

It is a tag of the repository, not an announced release: no package
repository offers it, and the RPM package is built from the sources
(`README.md`, "Install").

### Added

Explore, search and lists:

- An Explore page: the categories as tiles, tinted with the colours of the
  colour scheme, then the "Mageia Selection", a fixed list of applications in
  a commented text file a distribution can edit. An entry of the list makes a
  card once a source describes it as an application.
- One entry per application, whatever its source: an application that Mageia
  and Flathub both have, even under two identifiers, is listed once, and the
  button of its page chooses the source. The pairs that cannot be guessed are
  in `emporium-same-applications.txt`, which distributions can edit.
- A preferred source, at the top of Preferences. It is Flatpak at first: an
  application that exists as a Flatpak and as a package of Mageia is listed
  and installed from Flatpak until that is changed.
- Chips for the sub-categories on the page of a category; they keep the
  search.

Installed, Updates and the page of an application:

- Installed: a list or tiles, in sections by type (applications, add-ons,
  application support, system software), with an "RPM" or "Flatpak" badge on
  each application. The choice between list and tiles is kept.
- Updates: on each row the badge of the source, and the old and new versions
  in a column of their own.
- The page of an application: a banner tinted with the colour of the icon,
  then tiles for the version, the size, the licence and the age rating, and a
  formatted description. When the publisher wrote no description in the
  language of the session, the comment of the installed desktop file in that
  language is shown above it.

Sources:

- A Sources page in plain words. Flathub is one switch; Mageia is always on;
  one switch "Non-free software and codecs" stands for Nonfree, Tainted and
  their updates; two switches for the 32-bit software; one line for the
  firmware. "Advanced Settings…" has one switch per repository, as Discover.
- Flatpak "for me only" or "for the whole computer": asked when Flathub is
  added. "For me only", the default, needs no password.
- "Add Source…" for Flatpak takes an address or a `.flatpakrepo` file.
- When urpmi, the tool of the update applet of Mageia, uses the Tainted or
  Nonfree repositories and dnf does not, Explore and Updates say so and offer
  to enable the same ones for dnf. Without them, an update could replace the
  tainted build of a package.

Keyboard:

- A page that lists the keyboard shortcuts (Ctrl+Alt+,), and a keyboard path
  for what the new pages do.

Package:

- An RPM package for Mageia 10 (`tools/build-rpm.sh`). It puts its files in
  `/usr/lib64/emporium`, next to the package `discover` of Mageia, which it
  requires and does not change.
- An optional package, `emporium-polkit-keep`, that nothing requires or
  recommends: polkit keeps the password for one hour instead of 5 minutes,
  for every program and not only Emporium. Read `docs/POLKIT.md` (in French)
  before installing it. `dnf remove emporium-polkit-keep` undoes it.

### Changed

- Tabs instead of a sidebar: Explore, Installed, Updates and Plasma (the
  add-ons) are in the header with the search field; on a narrow window the
  field folds into a button, then the tabs go to the bottom. The menu has
  Preferences (Ctrl+Shift+,), Sources, Keyboard Shortcuts and About.
- Emporium has its own name, icon, version, configuration (`emporiumrc`) and
  cache (`~/.cache/emporium`), and its own name on the session bus. It can
  run at the same time as Discover, and never loads its plugins. It follows
  one setting of Discover, "apply updates at the next restart" of System
  Settings.
- The files stay with Discover: a `.rpm` file, a Flatpak file, and the links
  `appstream:` and `flatpak+https:` always open in Discover, never in
  Emporium, because the launcher of the package declares no file type (no
  `MimeType`). `emporium FILE` opens one from a terminal.
- Reviews and ratings are off by default: no stars, no reviews and no
  request to `odrs.gnome.org` until "Show Reviews" is turned on in
  Preferences.
- The package lists are really refreshed at the start (at most once an hour)
  and with F5: Discover shows the lists PackageKit has, which could hide an
  update for two days.
- While PackageKit refreshes its lists, Emporium waits for it. The Discover
  engine reported "Did not receive a reply" with the PackageKit 1.3.5 of
  Mageia 10, which answers no call during that time.
- Without network at the start, no error window: the updates that were known
  stay listed, and the page says "Could not check for updates".
- Removing a package that another installed package requires is refused at
  once, with the name of that package, before any password; removing one that
  takes other applications with it names them. Libraries are no longer
  listed.
- Cancel is offered only while it works: it is grey while the password is
  asked and as soon as dnf changes the system.
- Progress: a percentage is written only when it is known, it does not go
  back during one operation, and the bar of a Flatpak installation follows
  the size of the downloads.
- What a catalogue or a repository says (names, summaries, licences, list of
  changes) is shown as text. In the long description and the list of changes,
  only simple formatting is kept: no image is loaded from there.
- Flathub comes before Flathub Beta when both are there: the beta is only
  taken when it is chosen.
- An application whose package has no description of its own (Firefox and
  Thunderbird of Mageia) is recognised as installed, with the description of
  Flathub when Flathub is there.
- A maximised window stays maximised when a dialog opens.
- The program and its package are under the GPL version 3 only: one file it
  is built from, `discover/PowerManagementInterface.cpp`, needs version 3.
  The source files keep their own licences.

### Removed

- The sidebar, and with it the filter by category on the results of a global
  search: open the category first, then search in it.
- From the home page: the featured banner, "Most Popular", "Editor's Choice"
  and "Newly Published & Recently Updated". The two "Highest-Rated" rows show
  only while reviews are on.
- The Install button on the rows of the search results and of the
  categories: installing is done from the page of the application, where the
  source can be chosen.
- "Make Default" for a source (the preferred source replaces it), and the
  "Missing Backends" list, which offered packages of Discover.
- The usage statistics of Discover (KUserFeedback): never loaded.
- The links `snap:` and `apt:`, and the word "snap" in the launcher: Emporium
  has no backend for them.
- The settings module and the update notifier of Discover are not built: the
  ones of Mageia stay in charge, and the notifier opens Discover.
- The "Refresh" entry of the menu (F5, and the button of Updates, remain),
  and, on the About page, the list of libraries and the pictures of the
  authors.

### Known limits

- Mageia 10 on x86_64 only. Nothing else is tested.
- No package repository: an update of Emporium is a new build, by hand
  (`README.md`, "Install").
- During the update of RPM packages the percentage is often unknown, and only
  a sign of work is shown.
- "What's New" does not appear on the page of an application, as in Discover
  6.5.6; the Updates page has the list of changes.
- Emporium contacts servers at every start, for the add-ons of Plasma and
  the firmware among others: `docs/PRIVACY.md` lists them and says how to
  avoid them.
- The update applet of Mageia uses urpmi and its own list of repositories,
  not the one of Emporium.
- Only French has a translation of the texts written for Emporium; in the
  other languages they are in English, next to the translated texts of
  Discover.

### Files of Discover that are modified

The backends, the engine and the C++ of the application are the ones of
Discover, except the files listed with a reason for each in
`docs/internal/STATE.md`, "Moving to a newer Discover", table A;
`tools/check.sh` fails when that table misses one. The command line options
and the internal names (plugins, libraries, QML modules) are unchanged;
`emporium --listmodes` names the pages that `--mode` opens.

[Unreleased]: https://github.com/VertOurs/Emporium/compare/emporium-v1.0.0...Main
[1.0.0]: https://github.com/VertOurs/Emporium/compare/v6.5.6...emporium-v1.0.0
