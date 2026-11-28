"""Acchan on the KDE Plasma desktop: a KDE port of Nyarch Linux's DesktopPuppet (GTK).

A transparent window covering the screen shows the Live2D viewer in Qt's web engine. Clicks go
through it except over the model; KWin keeps it above or below other windows and reports the
cursor so Acchan looks at it. Nyarch Assistant drives it over the same local API as the original.
"""
from __future__ import annotations

import argparse
import json
import os
import signal
import sys
import threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlencode, urljoin

from PySide6.QtCore import QObject, QRect, Qt, QTimer, QUrl, Signal, Slot
from PySide6.QtGui import QColor, QGuiApplication, QRegion
from PySide6.QtWebEngineCore import QWebEnginePage
from PySide6.QtWebEngineWidgets import QWebEngineView
from PySide6.QtWidgets import QApplication

from . import api, kwin
from .geometry import AREA_JS, model_area

DEFAULT_VIEWER = "/usr/share/nyarchassistant/data/live2d/web/build"
DEFAULT_MODEL = "Arch/arch chan model0.model3.json"


def serve_viewer(folder: str) -> str:
    """Serve the Live2D viewer folder on 127.0.0.1 (random port); returns its address."""
    handler = partial(SimpleHTTPRequestHandler, directory=folder)
    handler.log_message = lambda *a: None        # type: ignore[assignment]
    httpd = ThreadingHTTPServer(("127.0.0.1", 0), handler)
    httpd.daemon_threads = True
    threading.Thread(target=httpd.serve_forever, daemon=True, name="viewer").start()
    return f"http://127.0.0.1:{httpd.server_address[1]}/"


def js_str(s: str) -> str:
    """A JavaScript string literal (the original pasted names into quotes unescaped)."""
    return json.dumps(s)


class Bridge(QObject, api.Target):
    """Receives API calls on the server thread and hands them to the GUI thread."""
    run_js = Signal(str)
    settings = Signal(dict)
    overlay = Signal(str)
    look = Signal(int, int)
    query = Signal(str, object)                   # (script, holder) for answers from the page

    def _ask(self, script: str) -> list:
        holder = {"event": threading.Event(), "value": None}
        self.query.emit(script, holder)
        holder["event"].wait(3)
        try:
            return json.loads(holder["value"] or "[]")
        except (TypeError, json.JSONDecodeError):
            return []

    def get_expressions(self) -> list:
        return self._ask("get_expressions_json()")

    def get_motions(self) -> list:
        # The original returns motion names: the "name" if set, else the file's base name.
        out = []
        self._groups = self._ask("get_motions_json()")
        for group in self._groups:
            for m in group.get("motions", []) if isinstance(group, dict) else []:
                name = m.get("name") or str(m.get("file", "")).split("/")[-1].split(".")[0]
                if name:
                    out.append(name)
        return out

    def _motion_file(self, motion: str) -> str | None:
        groups = getattr(self, "_groups", None) or self._ask("get_motions_json()")
        for g in groups:
            if not isinstance(g, dict):
                continue
            if motion == g.get("groupName"):
                return motion
            for m in g.get("motions", []):
                f = str(m.get("file", ""))
                if motion in (m.get("name"), f.split("/")[-1].split(".")[0]):
                    return f
        return None

    def set_expression(self, name: str) -> None:
        self.run_js.emit(f"set_expression({js_str(name)})")

    def do_motion(self, name: str) -> None:
        f = self._motion_file(name)
        if f is not None:
            self.run_js.emit(f"do_motion({js_str(f)})")

    def set_mouth(self, amplitude: float) -> None:
        self.run_js.emit(f"set_mouth_y({float(amplitude)})")

    def set_settings(self, settings: dict) -> None:
        self.settings.emit(settings)

    def set_overlay(self, mode: str) -> None:
        self.overlay.emit(mode)

    def cursor(self, x: int, y: int) -> None:
        self.look.emit(x, y)


class Pet(QWebEngineView):
    def __init__(self, args, bridge: Bridge) -> None:
        super().__init__()
        self.args = args
        self.extra_w, self.extra_h = 0.56, 1.0
        self.model, self.scale = DEFAULT_MODEL, float(args.scale)
        self.address = serve_viewer(args.viewer) if os.path.isdir(args.viewer) else None
        self.loaded = False
        self.overlay_mode = args.mode

        self.setWindowTitle("nyarchpet")
        self.setWindowFlags(Qt.WindowType.FramelessWindowHint | Qt.WindowType.Tool)
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground)
        self.page().setBackgroundColor(QColor(0, 0, 0, 0))
        self.loadFinished.connect(self._loaded)

        screen = self._screen()
        self.resize(screen.geometry().size())

        bridge.run_js.connect(self._js)
        bridge.settings.connect(self._settings)
        bridge.overlay.connect(self._overlay)
        bridge.look.connect(self._look)
        bridge.query.connect(self._query)

        self.timer = QTimer(self, interval=500, timeout=self._update_area)
        self.timer.start()
        self._reload()

    def _screen(self):
        for s in QGuiApplication.screens():
            if self.args.monitor and s.name() == self.args.monitor:
                return s
        return QGuiApplication.primaryScreen()

    # --------------------------------------------------------------- viewer
    def _reload(self) -> None:
        if not self.address:
            return
        self.loaded = False
        q = urlencode({"model": self.model, "bg": "transparent", "scale": self.scale / 100})
        self.load(QUrl(urljoin(self.address, f"?{q}")))

    @Slot(bool)
    def _loaded(self, ok: bool) -> None:
        self.loaded = ok

    @Slot(str)
    def _js(self, script: str) -> None:
        if self.loaded:
            self.page().runJavaScript(script)

    @Slot(str, object)
    def _query(self, script: str, holder: dict) -> None:
        if not self.loaded:
            holder["event"].set()
            return

        def done(value):
            holder["value"] = value
            holder["event"].set()
        self.page().runJavaScript(script, 0, done)

    @Slot(dict)
    def _settings(self, s: dict) -> None:
        self.extra_w = s.get("extra_w", s.get("extra_scale_w", self.extra_w))
        self.extra_h = s.get("extra_h", s.get("extra_scale_h", self.extra_h))
        changed = False
        for key in ("model", "scale", "address"):
            if key in s and s[key] != getattr(self, key):
                setattr(self, key, s[key])
                changed = True
        if changed:
            self._reload()

    # --------------------------------------------------------------- desktop
    @Slot(str)
    def _overlay(self, mode: str) -> None:
        self.overlay_mode = mode
        ok, msg = kwin.load(mode == "overlay", self.args.monitor, self.args.port)
        if not ok:
            print(msg, file=sys.stderr)

    @Slot(int, int)
    def _look(self, x: int, y: int) -> None:
        if self.loaded:
            self.page().runJavaScript(f"model_proxy.focus({int(x)}, {int(y)});")

    def _update_area(self) -> None:
        if not self.loaded:
            self._set_input(None)
            return
        self.page().runJavaScript(AREA_JS, 0, self._area_ready)

    def _area_ready(self, value) -> None:
        self._set_input(model_area(value, float(self.extra_w), float(self.extra_h)))

    def _set_input(self, area) -> None:
        # Input only over the model; elsewhere clicks reach the windows underneath.
        # (An empty mask would mean "the whole window", so use a 1-pixel corner instead.)
        handle = self.windowHandle()
        if handle is not None:
            handle.setMask(QRegion(QRect(*area)) if area else QRegion(QRect(0, 0, 1, 1)))


def main() -> int:
    p = argparse.ArgumentParser(prog="nyarch-puppet-kde", description="Acchan on the KDE Plasma desktop.")
    p.add_argument("--monitor", help="Monitor connector to show the pet on, e.g. eDP-1 (default: primary)")
    p.add_argument("--mode", choices=("overlay", "background"), default="overlay",
                   help="Above other windows (overlay) or below them (background)")
    p.add_argument("--scale", type=float, default=40, metavar="PERCENT",
                   help="Size of Acchan in percent (default 40; 100 fills most of the screen). "
                        "Nyarch Assistant's Zoom Model setting replaces it once connected.")
    p.add_argument("--viewer", default=DEFAULT_VIEWER, help="Live2D viewer folder (default: the one Nyarch Assistant installs)")
    p.add_argument("--port", type=int, default=api.PORT, help=argparse.SUPPRESS)
    args = p.parse_args()
    if not 5 <= args.scale <= 300:
        p.error("--scale must be between 5 and 300")

    if "KDE" not in os.environ.get("XDG_CURRENT_DESKTOP", "").upper().split(":"):
        print("nyarch-puppet-kde is for KDE Plasma (KWin places its window).", file=sys.stderr)
        return 1

    app = QApplication(sys.argv)
    app.setDesktopFileName(kwin.APP_ID)          # Wayland app id; KWin's script finds the window by it
    app.setApplicationName("nyarch-puppet-kde")

    bridge = Bridge()
    try:
        httpd = api.start(bridge, args.port)
    except OSError:
        print("A pet is already running (its port is in use).", file=sys.stderr)
        return 0
    if not os.path.isdir(args.viewer):
        print(f"No Live2D viewer at {args.viewer}; waiting for Nyarch Assistant to send one.", file=sys.stderr)

    pet = Pet(args, bridge)
    ok, msg = kwin.load(args.mode == "overlay", args.monitor, args.port)
    if not ok:
        print(msg + " The pet still shows, but KWin won't keep it in place.", file=sys.stderr)
    pet.show()
    app.aboutToQuit.connect(kwin.unload)
    app.aboutToQuit.connect(httpd.shutdown)
    # Nyarch Assistant stops the pet with SIGTERM: quit cleanly so KWin's script is unloaded too.
    # (Python only sees signals when it runs, hence the idle timer.)
    for sig in (signal.SIGTERM, signal.SIGINT):
        signal.signal(sig, lambda *_: app.quit())
    tick = QTimer(interval=300, timeout=lambda: None)
    tick.start()
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
