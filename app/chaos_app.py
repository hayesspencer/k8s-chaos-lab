"""Tiny HTTP server with environment-driven failure modes.

Knobs (all read once at startup):
  CRASH_AT_START=1        → exit(1) before serving (drives CrashLoopBackOff)
  STARTUP_DELAY_SECONDS=N → sleep N seconds before serving (drives slow startup / readiness)
  MEMORY_LEAK_MB=N        → allocate N MB at startup (combine with low memory limit for OOMKilled)
  VERSION=string          → returned by / so rollout visibility is obvious

Stdlib only. Two endpoints:
  GET /healthz → 200 always (liveness)
  GET /        → {"status":"ok","version":...,"hostname":...}
"""

import json
import os
import socket
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

VERSION = os.environ.get("VERSION", "v1")
HOSTNAME = socket.gethostname()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        sys.stderr.write(f"[{self.address_string()}] {format % args}\n")

    def do_GET(self):
        if self.path == "/healthz":
            self._json(200, {"status": "ok"})
        elif self.path == "/":
            self._json(200, {"status": "ok", "version": VERSION, "hostname": HOSTNAME})
        else:
            self._json(404, {"error": "not_found"})

    def _json(self, status, body):
        payload = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)


def main():
    # Crash-at-start runs before anything else, so kubelet sees an instant exit.
    if os.environ.get("CRASH_AT_START") == "1":
        print(f"CRASH_AT_START is set, exiting immediately (version={VERSION})", flush=True)
        sys.exit(1)

    delay = int(os.environ.get("STARTUP_DELAY_SECONDS", "0"))
    if delay > 0:
        print(f"Sleeping {delay}s before starting server", flush=True)
        time.sleep(delay)

    leak_mb = int(os.environ.get("MEMORY_LEAK_MB", "0"))
    held = []
    if leak_mb > 0:
        print(f"Allocating {leak_mb}MB to simulate memory pressure", flush=True)
        # Write a non-zero byte to every page so the kernel can't use COW zero
        # pages — this is what actually charges the cgroup and triggers OOMKill
        # when the limit is set lower than `leak_mb`.
        buf = bytearray(leak_mb * 1024 * 1024)
        for i in range(0, len(buf), 4096):
            buf[i] = 1
        held.append(buf)

    port = int(os.environ.get("PORT", "8080"))
    server = ThreadingHTTPServer(("0.0.0.0", port), Handler)
    print(f"chaos-app version={VERSION} listening on :{port}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        server.shutdown()


if __name__ == "__main__":
    main()
