# Nyarch Desktop Puppet for KDE: Nyarch Assistant extension.
#
# Based on DesktopPuppet's puppet_extension.py by Nyarch Linux (GPL-3.0), changed for KDE Plasma:
#   - starts the KDE pet (nyarch-puppet-kde, installed as a package) instead of git-cloning and
#     running the GTK one, so nothing is downloaded or updated behind your back
#   - uses the Live2D viewer that the nyarchassistant package installs
#   - drops the GNOME Shell extension settings
#   - sends the overlay switch to the route the pet listens on (upstream posts /set_overlay with
#     an "expression" field, which the original pet doesn't handle)
#
# This program is free software: you can redistribute it and/or modify it under the terms of the
# GNU General Public License as published by the Free Software Foundation, either version 3 of the
# License, or (at your option) any later version.
import os
import shutil
import subprocess
import threading
from http.server import HTTPServer, SimpleHTTPRequestHandler
from time import sleep

import requests
from gi.repository import GLib, Gtk
from livepng import LivePNG
from pydub import AudioSegment

from .extensions import NewelleExtension
from .handlers.avatar import AvatarHandler
from .handlers.tts import TTSHandler

PET = "nyarch-puppet-kde"
SYSTEM_VIEWER = "/usr/share/nyarchassistant/data/live2d/web/build"


class NyarchDesktopPuppetKDE(NewelleExtension):
    name = "Nyarch Desktop Puppet (KDE)"
    id = "puppet_kde"

    def get_avatar_handlers(self) -> list[dict]:
        return [{
            "key": "puppet_kde",
            "title": "Nyarch Desktop Puppet (KDE)",
            "description": "Acchan on your KDE Plasma desktop",
            "class": Live2DPuppetKDEAvatarHandler,
        }]


class Live2DPuppetKDEAvatarHandler(AvatarHandler):
    key = "puppet_kde"
    base_url = "http://127.0.0.1:42943"

    def __init__(self, settings, path: str):
        super().__init__(settings, path)
        self.webview_path = SYSTEM_VIEWER
        self.models_dir = os.path.join(self.webview_path, "models")
        self._puppet_process = None
        self.httpd = None

    def get_available_models(self):
        found = []
        for root, _, files in os.walk(self.models_dir):
            for f in files:
                if f.endswith(".model3.json") or f.endswith(".model.json"):
                    name = f.removesuffix(".model3.json").removesuffix(".model.json")
                    found.append((name, os.path.relpath(os.path.join(root, f), self.models_dir)))
        return found

    def get_extra_settings(self) -> list:
        return [
            {
                "key": "model",
                "title": _("Live2D Model"),
                "description": _("Live2D Model to use"),
                "type": "combo",
                "values": self.get_available_models(),
                "default": "Arch/arch chan model0.model3.json",
                "folder": os.path.abspath(self.models_dir),
                "refresh": lambda x: self.settings_update(),
            },
            {
                "key": "start_window_server",
                "title": "Automatically run puppet",
                "description": "Start Acchan on the desktop together with the assistant",
                "type": "toggle",
                "default": True,
            },
            {
                "key": "background",
                "title": "Keep below windows",
                "description": "Show Acchan behind your windows instead of above them",
                "type": "toggle",
                "default": False,
            },
            {
                "key": "fps",
                "title": _("Lipsync Framerate"),
                "description": _("Maximum amount of frames to generate for lipsync"),
                "type": "range", "min": 5, "max": 30, "default": 10.0, "round-digits": 0,
            },
            {
                "key": "scale",
                "title": _("Zoom Model"),
                "description": _("Zoom the Live2D model"),
                "type": "range", "min": 5, "max": 300, "default": 100, "round-digits": 0,
            },
            {
                "key": "extra_w",
                "title": _("Extra Scaling Width"),
                "description": _("Extra scaling width for the input. Make it smaller than one if the input area takes too much width"),
                "type": "range", "min": 0, "max": 2, "default": 0.56, "round-digits": 2,
            },
            {
                "key": "extra_h",
                "title": _("Extra Scaling Height"),
                "description": _("Extra scaling height for the input. Make it smaller than one if the input area takes too much height"),
                "type": "range", "min": 0, "max": 2, "default": 1, "round-digits": 2,
            },
            {
                "key": "automatic_hide",
                "title": "Bring forward while talking",
                "description": "Show Acchan above your windows while she talks, then put her back",
                "type": "toggle",
                "default": False,
            },
        ]

    def is_installed(self) -> bool:
        return shutil.which(PET) is not None and os.path.isdir(self.webview_path)

    def install(self):
        # Nothing to download: the pet and the viewer come from packages (see the README).
        pass

    def _mode(self) -> str:
        return "background" if self.get_setting("background") else "overlay"

    def start_desktop_puppet_process(self):
        if not self.get_setting("start_window_server") or shutil.which(PET) is None:
            return
        self._puppet_process = subprocess.Popen([PET, "--mode", self._mode(), "--viewer", self.webview_path])

    def stop_desktop_puppet_process(self):
        p, self._puppet_process = self._puppet_process, None
        if p is not None and p.poll() is None:
            p.terminate()
            try:
                p.wait(5)
            except subprocess.TimeoutExpired:
                p.kill()

    def __start_webserver(self):
        folder = self.webview_path

        class Handler(SimpleHTTPRequestHandler):
            def __init__(self, *a, **k):
                super().__init__(*a, directory=folder, **k)

            def log_message(self, *a):
                pass

        self.httpd = HTTPServer(("127.0.0.1", 0), Handler)
        self.model_webserver_address = "http://127.0.0.1:" + str(self.httpd.server_address[1])
        threading.Thread(target=self.update_address).start()
        self.httpd.serve_forever()

    def update_address(self):
        try:
            sleep(3)
            settings = {"address": self.model_webserver_address, "model": self.get_setting("model"),
                        "scale": self.get_setting("scale"), "extra_w": self.get_setting("extra_w"),
                        "extra_h": self.get_setting("extra_h")}
            requests.post(f"{self.base_url}/set_settings", json={"settings": settings}, timeout=5)
        except Exception as e:
            print(e)

    def restart_puppet(self):
        self.stop_desktop_puppet_process()
        sleep(1)
        self.start_desktop_puppet_process()
        GLib.timeout_add(2000, lambda: threading.Thread(target=self.update_address).start() and False)

    def create_gtk_widget(self) -> Gtk.Widget:
        threading.Thread(target=self.__start_webserver, daemon=True).start()
        threading.Thread(target=self.start_desktop_puppet_process, daemon=True).start()
        box = Gtk.Box(hexpand=True, vexpand=True)
        reload_button = Gtk.Button(hexpand=True, vexpand=True, child=Gtk.Label(label="Reload puppet"))
        reload_button.connect("clicked", lambda x: threading.Thread(target=self.update_address).start())
        box.append(reload_button)
        restart_button = Gtk.Button(hexpand=True, vexpand=True, child=Gtk.Label(label="Restart puppet"))
        restart_button.connect("clicked", lambda x: threading.Thread(target=self.restart_puppet).start())
        box.append(restart_button)
        return box

    def destroy(self, add=None):
        if self.httpd is not None:
            self.httpd.shutdown()
        self.stop_desktop_puppet_process()

    def get_expressions(self):
        try:
            r = requests.get(f"{self.base_url}/expressions", timeout=5)
            return r.json() if r.status_code == 200 else []
        except Exception:
            return []

    def set_expression(self, expression: str):
        requests.post(f"{self.base_url}/expression", json={"expression": expression}, timeout=5)

    def get_motions(self):
        try:
            r = requests.get(f"{self.base_url}/motions", timeout=5)
            return r.json() if r.status_code == 200 else []
        except Exception:
            return []

    def do_motion(self, motion: str):
        requests.post(f"{self.base_url}/motion", json={"motion": motion}, timeout=5)

    def set_overlay(self, overlay: str):
        requests.post(f"{self.base_url}/overlay", json={"overlay": overlay}, timeout=5)

    def speak(self, path: str, tts: TTSHandler, frame_rate: int):
        tts.stop()
        if self.get_setting("automatic_hide"):
            self.set_overlay("overlay")
        audio = AudioSegment.from_file(path)
        amplitudes = LivePNG.calculate_amplitudes(audio.frame_rate, audio.get_array_of_samples(), frame_rate=frame_rate)
        t1 = threading.Thread(target=self._start_animation, args=(amplitudes, frame_rate))
        t2 = threading.Thread(target=tts.playsound, args=(path,))
        t1.start(); t2.start(); t1.join(); t2.join()
        if self.get_setting("automatic_hide"):
            self.set_overlay(self._mode())

    def _start_animation(self, amplitudes: list[float], frame_rate=10):
        peak = max(amplitudes) or 1
        for amplitude in amplitudes:
            if self.stop_request:
                self.set_mouth(0)
                return
            self.set_mouth(amplitude / peak)
            sleep(1 / frame_rate)

    def set_mouth(self, value):
        requests.post(f"{self.base_url}/mouth", json={"amplitude": value}, timeout=5)
