"""Work out which of our laptops this is, using machines.json."""

import json
from dataclasses import dataclass, field
from pathlib import Path

from .discover import merged_extras
from .util import HOME, read, repo_dir

PACKAGED = Path("/usr/share/checkup/machines.json")
REPO = Path(__file__).resolve().parent.parent / "machines.json"


@dataclass
class Machine:
    id: str
    label: str
    cpu: str
    product: str
    checks: list = field(default_factory=list)
    detected_by: str = ""
    health: list = field(default_factory=list)   # laptop health tests (checkup/health.py)
    limits: dict = field(default_factory=dict)   # {"cpu": °C, "gpu": °C} warning thresholds
    guide: str = "guides/README.md"              # this laptop's guide, relative to the repo
    extras: dict = field(default_factory=dict)   # things found on the laptop by the scan (discover.py)
    kernel: str = ""                             # the one kernel package this laptop should have
    steps: str = ""                              # folder of this laptop's guide steps, e.g. steps/legion-i9
    name: str = ""                               # your own name for it, kept only on this computer

    @property
    def display(self):
        """The name to show: your own name for this computer if you gave it one, else the profile's label."""
        return self.name or self.label


def profiles():
    """All laptop profiles. The copy in the repo clone wins, so edits there apply."""
    for path in (repo_dir() / "machines.json", REPO, PACKAGED):
        if path.exists():
            data = json.loads(path.read_text())
            return {k: v for k, v in data.items() if not k.startswith("_")}
    return {}


CONFIG_FILE = HOME / ".config/checkup/config.json"


def nicknames():
    """Your own names for profiles ({id: name}). Stored only on this computer, never in the repo,
    so a name like "Mindy's laptop" doesn't end up on GitHub (fix log entries keep the profile label)."""
    try:
        names = json.loads(CONFIG_FILE.read_text()).get("names", {})
        return {k: str(v) for k, v in names.items() if str(v).strip()}
    except (OSError, ValueError, AttributeError):
        return {}


def cpu_model():
    for line in read("/proc/cpuinfo").splitlines():
        if line.startswith("model name"):
            return line.split(":", 1)[1].strip()
    return "unknown"


def product_name():
    parts = [read(f"/sys/class/dmi/id/{f}").strip() for f in ("sys_vendor", "product_family", "product_name", "product_version")]
    return " ".join(p for p in parts if p) or "unknown"


def detect(override=""):
    """Returns a Machine; id 'unknown' means the app should ask which laptop this is."""
    cpu, product = cpu_model(), product_name()
    profs = profiles()

    def make(mid, how):
        p = profs[mid]
        return Machine(mid, p.get("label", mid), cpu, product, list(p.get("checks", [])), how,
                       list(p.get("health", [])), dict(p.get("limits", {})), p.get("guide", "guides/README.md"),
                       merged_extras(p.get("extras", {}), mid), p.get("kernel", ""),
                       p.get("steps", ""), nicknames().get(mid, ""))

    if override == "none":   # "none of these": general checks only
        return Machine("unknown", "Other computer", cpu, product, ["updates", "reboot", "dns"], "your choice")
    # Laptops are recognised by hardware only, so no names need to be stored in the repo.
    if override in profs:
        return make(override, "your choice")
    for mid, p in profs.items():
        if any(h.lower() in cpu.lower() for h in p.get("cpu", [])):
            return make(mid, "processor")
    for mid, p in profs.items():
        if any(h.lower() in product.lower() for h in p.get("product", [])):
            return make(mid, "laptop model")
    return Machine("unknown", "Unrecognised computer", cpu, product, ["updates", "reboot", "dns"], "")
