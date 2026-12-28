"""Small HTTP server for liveness and readiness checks.

GET /healthz  returns 200 while the process is running.
GET /readyz   returns 200 when Postgres and Redis are reachable, else 503.
"""
import json
import logging
import threading
from collections.abc import Callable
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

log = logging.getLogger(__name__)


def start_health_server(port: int, ready_check: Callable[[], None]) -> ThreadingHTTPServer:
    class Handler(BaseHTTPRequestHandler):
        def _send(self, code: int, body: dict) -> None:
            payload = json.dumps(body).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)

        def do_GET(self) -> None:
            if self.path == "/healthz":
                self._send(200, {"status": "ok"})
            elif self.path == "/readyz":
                try:
                    ready_check()
                except Exception:  # noqa: BLE001
                    # Details go to the log, never the response (CR-14, SR-05).
                    log.exception("readiness check failed")
                    self._send(503, {"status": "not ready"})
                    return
                self._send(200, {"status": "ready"})
            else:
                self._send(404, {"detail": "not found"})

        def log_message(self, fmt: str, *args) -> None:
            log.debug(fmt, *args)

    # All interfaces inside the container so the orchestrator can probe it; the port is
    # never published to the host (CR-14).
    server = ThreadingHTTPServer(("0.0.0.0", port), Handler)  # nosec B104
    threading.Thread(target=server.serve_forever, daemon=True).start()
    log.info("health server listening on :%d", port)
    return server
