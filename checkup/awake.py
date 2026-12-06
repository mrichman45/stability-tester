"""Keep the computer awake and unlocked while a stability test runs.

Two layers, both released automatically if Checkup crashes or is killed:

* systemd-inhibit (logind): blocks suspend and the idle action, which covers
  KDE Plasma, Cinnamon and lid-less desktops.
* A small helper on the session bus that asks the desktop not to blank or
  lock the screen through org.freedesktop.ScreenSaver, which Plasma serves
  itself and Cinnamon serves through csd-screensaver-proxy (it forwards to
  the Cinnamon session's idle inhibitor). The desktop drops these
  inhibitions the moment the helper's connection closes, and the helper
  exits as soon as Checkup goes away (its stdin pipe closes). systemd-inhibit
  holds its lock around `cat` on the same kind of pipe, so a crashed Checkup
  can't leave sleep blocked.
"""

import os
import subprocess
import sys
from pathlib import Path

from .util import which

APP = "Checkup"
REASON = "Stability test running"


class KeepAwake:
    def __init__(self):
        self._procs = []

    @property
    def active(self):
        return any(p.poll() is None for p in self._procs)

    def start(self):
        if self._procs:
            return self.active
        if which("systemd-inhibit"):
            self._spawn(["systemd-inhibit", "--what=sleep:idle", f"--who={APP}",
                         f"--why={REASON}", "--mode=block", "cat"],
                        stdin=subprocess.PIPE)
        if os.environ.get("DBUS_SESSION_BUS_ADDRESS") or os.environ.get("XDG_RUNTIME_DIR"):
            root = str(Path(__file__).resolve().parent.parent)
            env = dict(os.environ, PYTHONPATH=root + os.pathsep + os.environ.get("PYTHONPATH", ""),
                       QT_QPA_PLATFORM="offscreen")
            self._spawn([sys.executable, "-m", "checkup.awake"], env=env, stdin=subprocess.PIPE)
        return self.active

    def _spawn(self, cmd, **kw):
        try:
            self._procs.append(subprocess.Popen(
                cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                **kw))
        except OSError:
            pass

    def stop(self):
        for p in self._procs:
            if p.poll() is None:
                try:
                    if p.stdin:
                        p.stdin.close()
                    p.terminate()
                    p.wait(timeout=3)
                except Exception:
                    try:
                        p.kill()
                    except Exception:
                        pass
        self._procs = []

    def __enter__(self):
        self.start()
        return self

    def __exit__(self, *exc):
        self.stop()


def _helper():
    """Hold the screen-saver inhibition until stdin closes."""
    from PySide6.QtDBus import QDBusConnection, QDBusInterface

    bus = QDBusConnection.sessionBus()
    if not bus.isConnected():
        return 1
    held = 0
    for path in ("/org/freedesktop/ScreenSaver", "/ScreenSaver"):
        iface = QDBusInterface("org.freedesktop.ScreenSaver", path,
                               "org.freedesktop.ScreenSaver", bus)
        if iface.isValid():
            reply = iface.call("Inhibit", APP, REASON)
            if not reply.errorMessage():
                held += 1
                break
    if not held:
        return 1
    # Block until Checkup closes our stdin or exits; the desktop then lifts
    # the inhibition because our bus connection is gone.
    try:
        sys.stdin.read()
    except Exception:
        pass
    return 0


if __name__ == "__main__":
    sys.exit(_helper())
