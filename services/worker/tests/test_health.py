import json
import socket
import urllib.error
import urllib.request

from worker.health import start_health_server


def _free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def _get(port: int, path: str) -> tuple[int, dict]:
    try:
        with urllib.request.urlopen(f"http://127.0.0.1:{port}{path}", timeout=2) as r:
            return r.status, json.loads(r.read())
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read())


def test_healthz_and_readyz():
    port = _free_port()
    server = start_health_server(port, lambda: None)
    try:
        assert _get(port, "/healthz") == (200, {"status": "ok"})
        assert _get(port, "/readyz") == (200, {"status": "ready"})
    finally:
        server.shutdown()


def test_readyz_reports_dependency_failure():
    def failing() -> None:
        raise ConnectionError("redis unreachable")

    port = _free_port()
    server = start_health_server(port, failing)
    try:
        code, body = _get(port, "/readyz")
        assert code == 503
        assert body == {"status": "not ready"}  # no "redis unreachable" detail (CR-14)
    finally:
        server.shutdown()
