/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQml

/*
 * How a script of this directory judges itself: every expectation written in
 * docs/TESTING.md ("Scripts on the real backends") is one check(); end()
 * prints the verdict and leaves the program with code 0 when every check
 * passed, 1 otherwise. tools/check-real.sh reads both the code and the line
 * "RESULT: PASS". A line "RESULT: FAIL" names the first failures only, and
 * stays under 300 characters (summary()).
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

    // The failures on the RESULT line: the first ones, each cut to 80
    // characters, the line under 300 characters. Each failure is whole on its
    // own line "MISMATCH:" above. On the second full run in the VM (19 Dec.),
    // a line of 2601 characters (11 error messages copied whole) did not
    // reach the report of tools/vm-acceptance.sh as a RESULT line.
    function summary(): string {
        let text = "";
        let shown = 0;
        for (const failure of failures) {
            let reason = String(failure).replace(/\s+/g, " ").trim();
            if (reason.length > 80) {
                reason = reason.slice(0, 79) + "…";
            }
            const next = text ? `${text}; ${reason}` : reason;
            if (next.length > 200) {
                break;
            }
            text = next;
            shown++;
        }
        if (shown < failures.length) {
            text += `${text ? "; " : ""}and ${failures.length - shown} more (lines MISMATCH)`;
        }
        return text;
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
            console.log(tag, `RESULT: FAIL (${failures.length} of ${passed + failures.length} checks): ${summary()}`);
            Qt.exit(1);
        }
    }
}
