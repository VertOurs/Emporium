#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
"""A web server on this machine that only writes down what it is asked.

For tools/check.sh (lot 16, point 2). The keyboard paths run with one
application of the dummy backend whose name holds a tag that names an image
on this server (EMPORIUM_DUMMY_MARKUP, DummyMarkup.h). A label that reads the
name as rich text asks the server for that image; a label that shows the
name as it is written asks nothing. After the run, the file of the requests
must be empty.

It listens on 127.0.0.1 only, on a port the system chooses, answers 404 to
everything and keeps at most 200 characters of each path.

Usage: tools/tests/markup-listener.py PORT_FILE REQUESTS_FILE
  PORT_FILE      written once the server listens: its port
  REQUESTS_FILE  one line per request: the method and the path
"""

import sys
from http.server import BaseHTTPRequestHandler, HTTPServer


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2
    port_file, requests_file = sys.argv[1:3]

    class Handler(BaseHTTPRequestHandler):
        def answer(self):
            with open(requests_file, "a", encoding="utf-8") as log:
                log.write(f"{self.command} {self.path[:200]}\n")
            self.send_error(404)

        do_GET = do_HEAD = do_POST = answer

        def log_message(self, *args):
            pass

    server = HTTPServer(("127.0.0.1", 0), Handler)
    open(requests_file, "w", encoding="utf-8").close()
    with open(port_file, "w", encoding="utf-8") as out:
        out.write(f"{server.server_address[1]}\n")
    server.serve_forever()
    return 0


if __name__ == "__main__":
    sys.exit(main())
