/*
 *   SPDX-FileCopyrightText: 2026 VertOurs (Raphaël Perrin)
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma Singleton

import QtQml

/*
 * The sources in plain words: the one table of names and descriptions used by
 * the Sources page (SoukSourcesPage.qml) and by its advanced settings
 * (SoukSourcesAdvancedPage.qml).
 *
 * A distribution can edit this file. A source is recognised by its
 * identifier alone, whatever the backend it comes from:
 *   - repositories of the distribution: the identifiers PackageKit gives. On
 *     Mageia 10 they are those of /etc/yum.repos.d/mageia-*.repo (package
 *     mageia-repos, read in a mageia:10 image on 2026-12-10):
 *     <channel>-<architecture>[-nonfree|-tainted][-debuginfo|-source], with
 *     the channels mageia, updates, updates_testing, backports and
 *     backports_testing and the architectures x86_64 and i686. Only
 *     mageia-x86_64 and updates-x86_64 are enabled on a new system.
 *   - firmware: the remotes of fwupd (/etc/fwupd/remotes.d/*.conf). The
 *     fwupd 2.1.1 of Mageia 10 has lvfs, lvfs-testing and vendor-directory
 *     (read in mageia:10 on 2026-12-11); lvfs-embargo comes with other
 *     builds of fwupd.
 *   - Flatpak: the names of the remotes (flathub…).
 *
 * Rule of the main page (owner, 2026-12-10): an ordinary user understands
 * every line of it. Whatever is not in "groups" is only listed in the
 * advanced settings.
 */
QtObject {
    id: labels

    /*
     * 1. The lines of the main page.
     *
     * Each group gathers the sources whose identifier matches "match" (a
     * regular expression, as a string) and shows them as one line:
     *   kind "always": an information, without a switch; the group is
     *                  meant to be on at all times.
     *   kind "switch": one switch for the whole group. A repository is
     *                  never on without its updates: they are in the same
     *                  group.
     * Groups that have the same "section" share a card. The title of the
     * card is sectionTitles[section], or the name of the backend the sources
     * come from ("Mageia 10") when there is none.
     * A group none of whose sources exists on the system is not shown.
     */
    readonly property var groups: [
        {
            id: "distribution",
            section: "distribution",
            kind: "always",
            match: "^(mageia|updates)-(x86_64|aarch64)$",
            name: i18ndc("emporium", "@item the repositories of the distribution; Mageia is its name", "Mageia"),
            description: i18ndc("emporium", "@info", "The free software Mageia maintains, with its security and bug fixes. Always on."),
        },
        {
            id: "nonfree",
            section: "distribution",
            kind: "switch",
            // Nonfree and Tainted, with their updates
            match: "^(mageia|updates)-(x86_64|aarch64)-(nonfree|tainted)$",
            name: i18ndc("emporium", "@option:check group of repositories", "Non-free software and codecs"),
            description: i18ndc("emporium", "@info", "NVIDIA drivers, firmware, Steam, audio and video codecs, DVD playback."),
        },
        {
            id: "32bit",
            section: "32bit",
            kind: "switch",
            match: "^(mageia|updates)-i686$",
            name: i18ndc("emporium", "@option:check group of repositories", "32-bit"),
            description: i18ndc("emporium", "@info", "The 32-bit version of the free software of Mageia. For Steam, Wine and old games."),
        },
        {
            id: "32bit-nonfree",
            section: "32bit",
            kind: "switch",
            match: "^(mageia|updates)-i686-(nonfree|tainted)$",
            name: i18ndc("emporium", "@option:check group of repositories", "32-bit non-free software and codecs"),
            description: i18ndc("emporium", "@info", "The 32-bit version of the non-free software and of the codecs."),
        },
        {
            id: "firmware",
            section: "firmware",
            kind: "switch",
            // The main remote of fwupd, the Linux Vendor Firmware Service
            match: "^lvfs$",
            name: i18ndc("emporium", "@option:check", "Hardware updates (firmware)"),
            description: i18ndc("emporium", "@info", "Updates provided by the makers of your computer and of its devices."),
        },
    ]

    readonly property var sectionTitles: ({
        "32bit": i18ndc("emporium", "@title:group", "32-bit Software"),
        // Without it the card is named by the fwupd backend: "Firmware
        // Updates", in French "Mises à jour des microprogrammes" (seen on
        // Mageia 10 on 2026-12-11), a third word for the same thing
        "firmware": i18ndc("emporium", "@title:group the card of the firmware updates", "Hardware"),
    })

    function group(id: string): var {
        return groups.find(group => group.id === id) ?? null;
    }

    // The group a source belongs to, or null: such a source is not listed
    // on its own on the main page
    function groupOf(sourceId: string): var {
        return groups.find(group => new RegExp(group.match).test(sourceId)) ?? null;
    }

    /*
     * 2. Single sources, for the advanced settings and the Flatpak remotes.
     *
     * describe() returns { name, description }; either can be empty, and
     * the page then keeps what the backend says (the name of a Flatpak
     * remote, the description dnf gives). An unknown source returns null.
     */

    // Sources that are on without anybody having asked: the main page does
    // not mention them among the "other sources that are on"
    readonly property var quietSources: ["vendor-directory", "vendor"]

    // Repositories of Mageia: what each channel is
    readonly property var channels: ({
        "mageia": {
            name: i18ndc("emporium", "@item the repositories of the distribution; Mageia is its name", "Mageia"),
            description: i18ndc("emporium", "@info", "The software of the release, as it was published."),
        },
        "updates": {
            name: i18ndc("emporium", "@item kind of repository", "Updates"),
            description: i18ndc("emporium", "@info", "Security and bug fixes."),
        },
        "updates_testing": {
            name: i18ndc("emporium", "@item kind of repository", "Updates being tested"),
            description: i18ndc("emporium", "@info", "Updates that are not validated yet. For testers: they can break the system."),
        },
        "backports": {
            name: i18ndc("emporium", "@item kind of repository", "Newer versions (backports)"),
            description: i18ndc("emporium", "@info", "Newer versions of some software, less tested than the release."),
        },
        "backports_testing": {
            name: i18ndc("emporium", "@item kind of repository", "Backports being tested"),
            description: i18ndc("emporium", "@info", "Backports that are not validated yet. For testers."),
        },
    })

    // Other sources, by identifier
    readonly property var singles: ({
        "lvfs": {
            name: i18ndc("emporium", "@item source of firmware", "Firmware from hardware makers (LVFS)"),
            description: i18ndc("emporium", "@info", "The Linux Vendor Firmware Service, where makers publish firmware for Linux."),
        },
        "lvfs-testing": {
            name: i18ndc("emporium", "@item source of firmware", "Firmware being tested"),
            description: i18ndc("emporium", "@info", "Firmware the makers have not validated yet. For testers."),
        },
        "lvfs-embargo": {
            name: i18ndc("emporium", "@item source of firmware", "Firmware under embargo"),
            description: i18ndc("emporium", "@info", "For hardware makers only: it needs an account."),
        },
        "vendor-directory": {
            name: i18ndc("emporium", "@item source of firmware", "Firmware shipped by the distribution"),
            description: i18ndc("emporium", "@info", "Firmware files installed by packages of the distribution, without any download."),
        },
        "flathub": {
            name: "",
            description: i18ndc("emporium", "@info", "The main catalog of Flatpak applications, published by their developers."),
        },
        "flathub-beta": {
            name: "",
            description: i18ndc("emporium", "@info", "Test versions of the applications of Flathub."),
        },
    })

    function describe(sourceId: string): var {
        if (singles.hasOwnProperty(sourceId)) {
            return singles[sourceId];
        }
        const match = /^(mageia|updates|updates_testing|backports|backports_testing)-([a-z0-9_]+)(?:-(nonfree|tainted))?(?:-(debuginfo|source))?$/.exec(sourceId);
        if (!match) {
            return null;
        }
        const channel = channels[match[1]];
        const qualifiers = [];
        let description = channel.description;
        if (match[3] === "nonfree") {
            qualifiers.push(i18ndc("emporium", "@item qualifier of a repository", "non-free"));
        } else if (match[3] === "tainted") {
            qualifiers.push(i18ndc("emporium", "@item qualifier of a repository: software that patents restrict in some countries", "patents"));
        }
        if (match[2] === "i686" || match[2] === "i586") {
            qualifiers.push(i18ndc("emporium", "@item qualifier of a repository", "32-bit"));
        }
        if (match[4] === "debuginfo") {
            qualifiers.push(i18ndc("emporium", "@item qualifier of a repository", "debugging"));
            description = i18ndc("emporium", "@info", "Debugging symbols, for developers who analyse crashes.");
        } else if (match[4] === "source") {
            qualifiers.push(i18ndc("emporium", "@item qualifier of a repository", "source code"));
            description = i18ndc("emporium", "@info", "Source code of the packages, for developers.");
        }
        const name = qualifiers.length > 0
            ? i18ndc("emporium", "@item %1 is a kind of repository such as Updates, %2 a list of qualifiers such as non-free, 32-bit", "%1 (%2)", channel.name, qualifiers.join(", "))
            : channel.name;
        return { name, description };
    }
}
