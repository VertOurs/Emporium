/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQml

/*
 * How a script of this directory judges itself: every expectation written in
 * docs/TESTING.md ("Scripts on the real backends") is one check(); end()
 * prints the verdict and leaves the program with code 0 when every check
 * passed, 1 otherwise. tools/check-real.sh reads both the code and the line
 * "RESULT: PASS".
 *
 * Qt.exit() and not Qt.quit(): after Qt.quit() the code of "emporium --test"
 * is the number of QML warnings of the run (DiscoverTestExecutor::finish()
 * in DiscoverObject.cpp), known ones included.
 */
QtObject {
    id: verdict

    // Prefix of the lines printed, the one of the script
    property string tag: "test:"
    property int passed: 0
    property var failures: []
    property bool over: false

    function check(ok: bool, what: string): bool {
        if (ok) {
            passed++;
            console.log(tag, "ok:", what);
        } else {
            failures = failures.concat([what]);
            console.log(tag, "MISMATCH:", what);
        }
        return ok;
    }

    function end(): void {
        if (over) {
            return;
        }
        over = true;
        // A script that checked nothing proves nothing
        if (failures.length === 0 && passed > 0) {
            console.log(tag, `RESULT: PASS (${passed} checks)`);
            Qt.exit(0);
        } else {
            console.log(tag, `RESULT: FAIL (${failures.length} of ${passed + failures.length} checks): ${failures.join("; ")}`);
            Qt.exit(1);
        }
    }
}
