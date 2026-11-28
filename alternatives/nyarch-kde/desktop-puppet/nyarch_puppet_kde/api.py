"""The pet's local control API, compatible with Nyarch DesktopPuppet's (port 42943).

Nyarch Assistant's puppet extension drives the pet through these routes:
  GET  /expressions             -> JSON list
  GET  /motions                 -> JSON list
  POST /expression  {"expression": name}
  POST /motion      {"motion": name}
  POST /mouth       {"amplitude": 0..1}
  POST /set_settings {"settings": {...}}
  POST /overlay     {"overlay": "overlay"|"background"}
KDE additions and fixes:
  POST /set_overlay {"overlay"|"expression": ...}   what the Assistant actually sends (upstream 404s it)
  POST /cursor      {"x": int, "y": int}            from the KWin script, relative to the pet window
Only 127.0.0.1 is listened on, and "address" settings must point at this machine.
"""
from __future__ import annotations

import json
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit

PORT = 42943
MAX_BODY = 64 * 1024


def local_address(url: str) -> bool:
    """True for http(s) URLs on this machine only (the pet loads them into an always-on-top view)."""
    try:
        u = urlsplit(url)
        port_ok = u.port is None or 0 < u.port < 65536
    except ValueError:
        return False
    return u.scheme in ("http", "https") and u.hostname in ("127.0.0.1", "localhost", "::1") and port_ok


def clean_settings(settings: dict) -> dict:
    """Keep the settings the pet understands, with the right types; drop anything else."""
    out: dict = {}
    if not isinstance(settings, dict):
        return out
    for key in ("extra_w", "extra_h", "extra_scale_w", "extra_scale_h", "scale"):
        if key in settings:
            try:
                out[key] = float(settings[key])
            except (TypeError, ValueError):
                pass
    if isinstance(settings.get("model"), str) and ".." not in settings["model"].split("/"):
        out["model"] = settings["model"]
    if isinstance(settings.get("address"), str) and local_address(settings["address"]):
        out["address"] = settings["address"]
    return out


class Target:
    """What the API controls. The Qt app implements these; tests use a fake."""

    def get_expressions(self) -> list: return []
    def get_motions(self) -> list: return []
    def set_expression(self, name: str) -> None: ...
    def do_motion(self, name: str) -> None: ...
    def set_mouth(self, amplitude: float) -> None: ...
    def set_settings(self, settings: dict) -> None: ...
    def set_overlay(self, mode: str) -> None: ...
    def cursor(self, x: int, y: int) -> None: ...


class _Handler(BaseHTTPRequestHandler):
    server_version = "nyarch-puppet-kde"

    def log_message(self, *args) -> None:       # quiet
        pass

    def _reply(self, code: int, body: bytes = b"", ctype: str = "text/plain") -> None:
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if body:
            self.wfile.write(body)

    def do_GET(self) -> None:
        t: Target = self.server.target          # type: ignore[attr-defined]
        if self.path == "/expressions":
            data = t.get_expressions()
        elif self.path == "/motions":
            data = t.get_motions()
        else:
            return self._reply(404)
        self._reply(200, json.dumps(data).encode(), "application/json")

    def do_POST(self) -> None:
        t: Target = self.server.target          # type: ignore[attr-defined]
        try:
            n = int(self.headers.get("Content-Length", 0))
        except ValueError:
            return self._reply(400, b"Bad length")
        if n < 0 or n > MAX_BODY:
            return self._reply(413, b"Too large")
        try:
            data = json.loads(self.rfile.read(n) or b"{}")
        except json.JSONDecodeError:
            return self._reply(400, b"Invalid JSON")
        if not isinstance(data, dict):
            return self._reply(400, b"Expected an object")

        def need(key, kind):
            v = data.get(key)
            return v if isinstance(v, kind) and not isinstance(v, bool) else None

        p = self.path
        if p == "/expression":
            v = need("expression", str)
            if v is None:
                return self._reply(400, b'Missing "expression"')
            t.set_expression(v)
        elif p == "/motion":
            v = need("motion", str)
            if v is None:
                return self._reply(400, b'Missing "motion"')
            t.do_motion(v)
        elif p == "/mouth":
            v = need("amplitude", (int, float))
            if v is None:
                return self._reply(400, b'Missing "amplitude"')
            t.set_mouth(max(0.0, min(1.0, float(v))))
        elif p == "/set_settings":
            s = data.get("settings")
            if not isinstance(s, dict):
                return self._reply(400, b'Missing "settings"')
            t.set_settings(clean_settings(s))
        elif p in ("/overlay", "/set_overlay"):
            v = need("overlay", str) or need("expression", str)
            if v not in ("overlay", "background"):
                return self._reply(400, b'"overlay" must be overlay or background')
            t.set_overlay(v)
        elif p == "/cursor":
            x, y = need("x", (int, float)), need("y", (int, float))
            if x is None or y is None:
                return self._reply(400, b'Missing "x"/"y"')
            t.cursor(int(x), int(y))
        else:
            return self._reply(404)
        self._reply(200)


def start(target: Target, port: int = PORT) -> ThreadingHTTPServer:
    """Serve on 127.0.0.1:port in a daemon thread. Raises OSError if the port is taken."""
    httpd = ThreadingHTTPServer(("127.0.0.1", port), _Handler)
    httpd.daemon_threads = True
    httpd.target = target                       # type: ignore[attr-defined]
    threading.Thread(target=httpd.serve_forever, daemon=True, name="puppet-api").start()
    return httpd
