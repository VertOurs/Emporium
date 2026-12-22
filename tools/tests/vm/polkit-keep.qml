/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick

/*
 * The password kept for one hour, the setting of the optional package
 * emporium-polkit-keep (docs/POLKIT.md, "Avec le paquet RPM"; lot 17, point
 * 6, in place of gesture 10 of the acceptance test of lot 15). Starting state
 * (set by the host): the link /run/polkit-1/polkitd.conf to a file with
 * ExpirationSeconds=3600, read by polkitd on a reload (not a restart),
 * nothing in /etc/polkit-1; KMines and KLines absent, no Flathub.
 *
 *   1. KMines is installed: one password window, the host types the password.
 *   2. "pkcheck --list-temp" shows an authorisation of package-install that
 *      expires in more than 55 minutes (check of the host).
 *   3. More than 5 minutes after the password, the time polkit keeps it
 *      without the setting, KLines is installed: no window. Another install
 *      on purpose: what is kept is kept for its own action, installing does
 *      not give the right to remove (docs/POLKIT.md).
 *   4. The host takes the setting away and checks that all is as at the start.
 *
 * On the bench a polkit rule stands for the password window: the host
 * answers "none" to its two checks, the scenario says what it cannot see
 * there, and does not wait for the 5 minutes.
 *
 *   tools/vm-acceptance.sh polkit-keep      in the VM
 *   tools/check-real.sh vm-polkit-keep      on the bench
 */
VmScenario {
    id: root

    maximumMinutes: 45

    // 300 s is what polkit keeps by default: 10 s more
    readonly property int pastTheDefault: 310
    property double typedAt: 0

    function install(id: string, name: string, then: var): void {
        app.openApplication("appstream://" + id);
        root.waitFor(() => {
            const button = root.findItem(root.page, item => item.objectName === "installOrRemoveButton" && item.visible && item.enabled);
            return button !== null && root.installControl()?.application.appstreamId === id;
        }, 120, `the page of ${name} has its Install button`, ok => {
            if (!root.check(ok, `the page of ${name} opens with its button`)
                    || !root.check(!root.installControl().application.isInstalled, `${name} is absent at the start`)) {
                root.finish();
                return;
            }
            root.say(`pressing "${root.installControl().action.text}"`);
            root.installControl().click();
            then();
        });
    }

    function waitInstalled(name: string, then: var): void {
        root.waitFor(() => root.installControl()?.application.isInstalled === true && root.installControl()?.isActive === false, 600, `${name} is installed`, installed => {
            root.check(installed, `${name} is installed, by what the backend says`);
            if (installed) {
                then();
            } else {
                root.finish();
            }
        });
    }

    function first(): void {
        root.install("org.kde.kmines", "KMines", () => {
            root.password("type", word => {
                root.typedAt = Date.now();
                root.check(word === "typed", `the first installation opened a password window and the password was typed: ${word}`);
            });
            root.waitInstalled("KMines", () => root.hostCheck("polkit-keep-one-hour", word => root.kept(word)));
        });
    }

    function kept(word: string): void {
        if (word === "none") {
            root.say("not seen here: a polkit rule stands for the password window, so neither how long polkit keeps the password nor the effect of the reload; the 5 minutes are not waited for");
            root.second("the same session, right after");
            return;
        }
        if (!root.check(word === "yes", `pkcheck --list-temp shows an authorisation of package-install for more than 55 minutes: ${word}`)) {
            root.finish();
            return;
        }
        root.waitFor(() => Date.now() - root.typedAt > root.pastTheDefault * 1000, root.pastTheDefault + 60,
                     `${root.pastTheDefault} s went by since the password`, () => root.second("more than 5 minutes after the password"));
    }

    // No password is asked for here: a window would be one nobody asked for, closed by the
    // host with Escape, and one more than windows() expects
    function second(when: string): void {
        root.install("org.kde.klines", "KLines", () => {
            root.waitInstalled("KLines", () => {
                root.say(`KLines was installed ${when} (${((Date.now() - root.typedAt) / 1000).toFixed(0)} s), without a request for the password`);
                root.shot("klines-installed", () => root.finish());
            });
        });
    }

    function finish(): void {
        root.hostCheck("polkit-keep-off", word => {
            if (word === "none") {
                root.say("not seen here: the setting taken away, there was none");
            } else {
                root.check(word === "yes", `the setting is taken away, polkit is as at the start, nothing in /etc/polkit-1: ${word}`);
            }
            root.end();
        });
    }

    onBegin: {
        root.windows(1, 1);
        root.first();
    }
}
