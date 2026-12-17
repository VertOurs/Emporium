/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import "../real"

/*
 * Gesture 3 of "Point 8 of the quality lot" (docs/internal/STATE.md): on the
 * Sources page, "Non-free software and codecs" on, then off. Expected: one
 * password window for the four repositories when turning on, where the host
 * types the password, and the sign of work behind it (on the picture of the
 * window); none when turning off (the answer is kept, auth_admin_keep,
 * docs/POLKIT.md). The rest is what group-switch.qml of the bench checks
 * (SwitchWatch.qml): the switch moves once per click, the count goes from 1
 * to 4, the repositories that are on at the end are those of the start.
 * Starting state: the non-free repositories off.
 *
 *   tools/vm-acceptance.sh group-nonfree      in the VM
 *   tools/check-real.sh vm-group-nonfree      on the bench
 */
SwitchWatch {
    id: root

    line: "group-nonfree"
    clicks: 2
    tag: "vm:"
    expectedStart: "off"
    expectedCount: 4
    expectedSameSourcesAtEnd: true
    beforeEnd: done => host.shot("group-off", () => done())

    onLineClicked: number => {
        if (number === 1) {
            host.windows(1, 1);
            host.password("type", word => root.say(`the host answered "${word}": the password window of the four repositories`));
        }
    }

    VmHost {
        id: host
        startedAt: root.startedAt
        onFailed: what => root.say("MISMATCH: " + what)
    }
}
