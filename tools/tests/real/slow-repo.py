#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# A repository of packages served slowly, for the scenarios of
# tools/check-real.sh about the refresh of the package lists (first-launch
# refresh lot, docs/internal/STATE.md). A refresh that downloads for less
# than the 25 seconds of a D-Bus call shows nothing: this server makes it last
# as long as the scenario wants, whatever the speed of the network of the day.
#
# It serves the files under ROOT (repositories made by createrepo_c, one
# directory each) on 127.0.0.1:PORT. The mode is read from the file CONTROL at
# every request, one line:
#   fast           every file at once
#   slow SECONDS   repomd.xml lasts SECONDS: its text, then an XML comment of
#                  spaces after the root element, sent at 2 KiB/s (dnf gives up
#                  below 1000 bytes/s for 30 s: "minrate" and "timeout")
#   fail           every request answers 503
#   once SECONDS NAME
#                  the next repomd.xml of the repository NAME (the first
#                  directory of the path) lasts SECONDS, as "slow" does; every
#                  other file at once, and that one too afterwards, until
#                  the mode changes (group switch lot: one change of a
#                  repository that lasts longer than the time-out of the page,
#                  whatever the order of the changes)
# A forced refresh downloads repomd.xml of every repository again, so it lasts
# at least SECONDS; a refresh that is not forced does not, while the
# metadata is younger than metadata_expire.
#
# Who writes what it reads: ROOT and CONTROL are written by tools/check-real.sh,
# as root, in a throw-away container; the requests come from dnf on the same
# machine. Bounds: SECONDS 0 to 600, a path of 200 characters at most, of
# letters, digits, ".", "_" and "-", whose real path is under ROOT, a file of
# 64 MiB at most; NAME as one element of such a path. A control line of
# another form is "fast". Each request is logged on stderr.
#
# Usage: slow-repo.py ROOT PORT CONTROL

import http.server
import os
import re
import sys
import threading
import time

RATE = 2048  # bytes per second, twice the minrate of dnf
CHUNK = 512
# A path the server answers: names of letters, digits, ".", "_" and "-" only
PATH = re.compile(r"^(/[A-Za-z0-9_][A-Za-z0-9._-]{0,99}){1,4}$")
NAME = re.compile(r"^[A-Za-z0-9_][A-Za-z0-9._-]{0,99}$")


def log(text):
    sys.stderr.write(f"slow-repo: {time.strftime('%H:%M:%S')} {text}\n")
    sys.stderr.flush()


def read_mode(control):
    """(mode, seconds, name); anything not understood is ("fast", 0, "")"""
    try:
        with open(control, encoding="ascii") as file:
            words = file.readline(200).split()
    except (OSError, UnicodeDecodeError):
        return ("fast", 0, "")
    if len(words) == 2 and words[0] == "slow" and words[1].isdigit():
        return ("slow", min(int(words[1]), 600), "")
    if len(words) == 3 and words[0] == "once" and words[1].isdigit() and NAME.match(words[2]):
        return ("once", min(int(words[1]), 600), words[2])
    if words == ["fail"]:
        return ("fail", 0, "")
    return ("fast", 0, "")


# Mode "once": whether its slow repomd.xml was sent, for the mode line it came from
ONCE_LOCK = threading.Lock()
ONCE_SENT = {"mode": None}


def slow_once(mode):
    """Whether this request is the one that the mode "once" makes slow"""
    with ONCE_LOCK:
        if ONCE_SENT["mode"] == mode:
            return False
        ONCE_SENT["mode"] = mode
        return True


class Handler(http.server.BaseHTTPRequestHandler):
    root = ""
    control = ""

    def log_message(self, format, *args):
        pass

    def do_HEAD(self):
        self.answer(send_body=False)

    def do_GET(self):
        self.answer(send_body=True)

    def answer(self, send_body):
        mode, seconds, name = read_mode(self.control)
        if mode != "once":
            with ONCE_LOCK:
                ONCE_SENT["mode"] = None
        path = self.path.split("?", 1)[0]
        # The file asked must be under ROOT, its real path checked
        root = os.path.realpath(self.root)
        file_path = os.path.realpath(os.path.join(root, path.lstrip("/")))
        if len(path) > 200 or not PATH.match(path) or not file_path.startswith(root + os.sep):
            log(f"refused: {path[:80]!r}")
            self.send_error(400)
            return
        if mode == "fail":
            log(f"{path}: 503 (mode fail)")
            self.send_error(503)
            return
        try:
            if os.path.getsize(file_path) > 64 * 1024 * 1024:
                raise OSError("too big")
            with open(file_path, "rb") as file:
                body = file.read()
        except OSError:
            log(f"{path}: 404")
            self.send_error(404)
            return
        slow = mode == "slow" and seconds > 0 and path.endswith("/repomd.xml")
        # Mode "once": the first GET of that repomd.xml only (a HEAD sends no body)
        if mode == "once" and seconds > 0 and send_body and path == f"/{name}/repodata/repomd.xml":
            slow = slow_once((mode, seconds, name))
        if slow:
            padding = max(0, seconds * RATE - len(body) - 8)
            body += b"<!--" + b" " * padding + b"-->\n"
        self.send_response(200)
        self.send_header("Content-Type", "application/xml" if path.endswith(".xml") else "application/octet-stream")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if not send_body:
            return
        started = time.monotonic()
        try:
            if slow:
                log(f"{path}: sent in {seconds} s")
                for start in range(0, len(body), CHUNK):
                    self.wfile.write(body[start:start + CHUNK])
                    self.wfile.flush()
                    time.sleep(CHUNK / RATE)
            else:
                self.wfile.write(body)
        except OSError as error:
            log(f"{path}: cut after {time.monotonic() - started:.1f} s ({error})")
            return
        # "(slow)" for every file sent slowly, the mode otherwise (tools/check-real.sh counts these lines)
        log(f"{path}: {len(body)} bytes in {time.monotonic() - started:.1f} s ({'slow' if slow else mode})")


def main():
    if len(sys.argv) != 4 or not sys.argv[2].isdigit():
        sys.stderr.write("usage: slow-repo.py ROOT PORT CONTROL\n")
        return 2
    Handler.root = sys.argv[1]
    Handler.control = sys.argv[3]
    server = http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[2])), Handler)
    server.daemon_threads = True
    log(f"serving {Handler.root} on 127.0.0.1:{sys.argv[2]}")
    server.serve_forever()
    return 0


if __name__ == "__main__":
    sys.exit(main())
