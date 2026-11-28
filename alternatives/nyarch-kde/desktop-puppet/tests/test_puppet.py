"""Run from desktop-puppet/:  python3 -m unittest discover -s tests"""
import json
import sys
import unittest
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from nyarch_puppet_kde import api, kwin  # noqa: E402
from nyarch_puppet_kde.geometry import model_area  # noqa: E402


class FakePet(api.Target):
    def __init__(self):
        self.calls = []

    def get_expressions(self): return ["Blink", "Smirk"]
    def get_motions(self): return ["arch_happy"]
    def set_expression(self, n): self.calls.append(("expression", n))
    def do_motion(self, n): self.calls.append(("motion", n))
    def set_mouth(self, a): self.calls.append(("mouth", a))
    def set_settings(self, s): self.calls.append(("settings", s))
    def set_overlay(self, m): self.calls.append(("overlay", m))
    def cursor(self, x, y): self.calls.append(("cursor", x, y))


class Api(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.pet = FakePet()
        cls.httpd = api.start(cls.pet, 0)
        cls.base = f"http://127.0.0.1:{cls.httpd.server_address[1]}"

    @classmethod
    def tearDownClass(cls):
        cls.httpd.shutdown()

    def setUp(self):
        self.pet.calls.clear()

    def post(self, path, body):
        req = urllib.request.Request(self.base + path, data=json.dumps(body).encode(), method="POST",
                                     headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=5) as r:
                return r.status
        except urllib.error.HTTPError as e:
            return e.code

    def test_assistant_reads_lists(self):
        with urllib.request.urlopen(self.base + "/expressions", timeout=5) as r:
            self.assertEqual(json.load(r), ["Blink", "Smirk"])

    def test_assistant_commands_reach_the_pet(self):
        self.assertEqual(self.post("/expression", {"expression": "Smirk"}), 200)
        self.assertEqual(self.post("/motion", {"motion": "arch_happy"}), 200)   # upstream also 404'd here
        self.assertEqual(self.post("/mouth", {"amplitude": 0.4}), 200)
        self.assertEqual(self.pet.calls, [("expression", "Smirk"), ("motion", "arch_happy"), ("mouth", 0.4)])

    def test_overlay_as_the_assistant_actually_sends_it(self):
        self.assertEqual(self.post("/set_overlay", {"expression": "overlay"}), 200)
        self.assertEqual(self.post("/overlay", {"overlay": "background"}), 200)
        self.assertEqual(self.post("/overlay", {"overlay": "rm -rf"}), 400)
        self.assertEqual(self.pet.calls, [("overlay", "overlay"), ("overlay", "background")])

    def test_mouth_is_clamped(self):
        self.post("/mouth", {"amplitude": 7})
        self.assertEqual(self.pet.calls, [("mouth", 1.0)])

    def test_bad_requests_rejected(self):
        self.assertEqual(self.post("/mouth", {"amplitude": "loud"}), 400)
        self.assertEqual(self.post("/nope", {}), 404)
        self.assertEqual(self.pet.calls, [])

    def test_only_local_addresses_are_loaded(self):
        self.post("/set_settings", {"settings": {"address": "https://example.com/", "model": "../../etc/x",
                                                   "scale": "120", "extra_w": 0.5, "junk": 1}})
        (_, s), = self.pet.calls
        self.assertEqual(s, {"scale": 120.0, "extra_w": 0.5})
        self.pet.calls.clear()
        self.post("/set_settings", {"settings": {"address": "http://127.0.0.1:40123"}})
        self.assertEqual(self.pet.calls, [("settings", {"address": "http://127.0.0.1:40123"})])

    def test_listens_on_loopback_only(self):
        self.assertEqual(self.httpd.server_address[0], "127.0.0.1")


class Geometry(unittest.TestCase):
    def test_area_is_narrowed_and_centred(self):
        x, y, w, h = model_area("1000,2000,100,50,0.5", 0.56, 1.0)
        self.assertLess(w, 500)                           # narrower than the full model box
        self.assertAlmostEqual(x + w / 2, 100 + 250, delta=1)   # same centre
        self.assertEqual(h, 1000)

    def test_unusable_results(self):
        self.assertIsNone(model_area("undefined", 1, 1))
        self.assertIsNone(model_area("0,0,0,0,0", 1, 1))


class KWinScript(unittest.TestCase):
    def test_modes_and_connector(self):
        over = kwin.script_text(True, "eDP-1", 42943)
        under = kwin.script_text(False, None, 42943)
        self.assertIn("overlay: true", over)
        self.assertIn('"eDP-1"', over)
        self.assertIn("overlay: false", under)
        self.assertIn('"http://127.0.0.1:42943"', under)

    def test_odd_connector_refused(self):
        with self.assertRaises(ValueError):
            kwin.script_text(True, '"); Workspace.stackingOrder.forEach(w => w.closeWindow()); ("', 42943)


if __name__ == "__main__":
    unittest.main()
