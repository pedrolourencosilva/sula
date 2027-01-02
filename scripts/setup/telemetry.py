"""`sula telemetry`: the usage statistics. Off until the person says yes, with no ID, at most once in a calendar week, so that the
answers of a week are the computers in use. The server is in system/telemetry; while `address` there is empty nothing is asked or sent."""
import json
import os
from pathlib import Path
import re
import sys
import time
import urllib.request

import receipt as record
import system as s
from ask import fail, table, yes

CHOICE = s.config / "sula/telemetry.json"      # not in options.json: that one says that sula was used (FirstUse)
SENT = record.folder / "telemetry-sent"        # the last week that was sent
CRASHES = record.folder / "crashes"            # written by scripts/start: when, and how it ended
BRANDS = {"0x1002": "amd", "0x10de": "nvidia", "0x8086": "intel"}
QUESTION = """
Usage statistics, sent once a week:

  Versions   Sula, Hyprland, Quickshell
  System     distribution, graphics brand, laptop or not,
             number of screens, number of crashes

No ID or IP address is stored.
To change it later: sula telemetry off
"""


def address():
    """Where it goes; "" when there is nowhere."""
    return (os.environ.get("SULA_TELEMETRY_ADDRESS") or s.read(s.root / "system/telemetry/address")).strip()


def choice():
    """True, False, or None when it was never answered."""
    try:
        said = json.loads(s.read(CHOICE))["send"]
    except (ValueError, KeyError, TypeError):
        return None
    return said if isinstance(said, bool) else None


def choose(send):
    CHOICE.parent.mkdir(parents=True, exist_ok=True)
    s.write(CHOICE, json.dumps({"send": send}) + "\n")


def ask():
    """None when there is nobody to answer: sula asks later, once."""
    if not address() or choice() is not None or not sys.stdin.isatty():
        return None
    print(QUESTION)
    return yes("Send usage statistics?", default=False)


def crashes(since=0):
    """[(when, signal)] of the shell, the oldest first."""
    rows = [row.split() for row in s.read(CRASHES).splitlines()]
    return [(int(row[0]), int(row[1]) - 128) for row in rows if len(row) == 2 and all(n.isdigit() for n in row) and int(row[0]) >= since]


def numbers(text):
    """Only the version. What git adds for a commit made here could tell one person from the others."""
    found = re.match(r"v?(\d+(?:\.\d+){1,3})", text or "")
    return found[1] if found else "none"


def brands():
    found = {BRANDS.get(s.read(card / "vendor").strip(), "other") for card in Path("/sys/bus/pci/devices").glob("*")
             if s.read(card / "class").startswith("0x03")}
    return "+".join(sorted(found)) or "other"


def laptop():
    kind = s.read("/sys/class/dmi/id/chassis_type").strip()
    return kind in ("8", "9", "10", "11", "14", "30", "31", "32") or kind in ("", "1", "2") and any(Path("/sys/class/backlight").glob("*"))


def screens():
    try:
        count = len(json.loads(s.says("hyprctl", "-j", "monitors")))
    except (ValueError, TypeError):
        return None
    return None if count == 0 else str(count) if count < 3 else "3+"


def fields():
    """All that is sent, by name. The server takes nothing else."""
    name = re.search(r'^ID="?([a-z0-9._-]{1,32})"?$', s.read("/etc/os-release"), re.M)
    count = len(crashes(time.time() - 7 * 86400))
    return {"sula": numbers(s.packaged() or s.says("git", "-C", str(s.root), "describe", "--tags", "--abbrev=0")),
            "hyprland": numbers(s.version("hyprland")), "quickshell": numbers(s.version("quickshell")),
            "distribution": name[1] if name else "other", "graphics": brands(), "laptop": "yes" if laptop() else "no",
            "screens": screens(), "crashes": "0" if count == 0 else "1-2" if count < 3 else "3+"}


def send():
    """Called by the shell from time to time while it is on (services/Telemetry.qml). Quiet: it tries again by itself."""
    week = time.strftime("%G-W%V", time.gmtime())   # as the server counts them
    if not address() or choice() is not True or s.read(SENT).strip() == week:
        return 0
    said = fields()
    if said["screens"] is None:   # not in Hyprland
        return 1
    request = urllib.request.Request(address(), json.dumps(said).encode(), {"Content-Type": "application/json", "User-Agent": "sula"})
    try:
        with urllib.request.urlopen(request, timeout=10) as answer:
            if answer.status != 204:
                return 1
    except (OSError, ValueError):
        return 1
    SENT.parent.mkdir(parents=True, exist_ok=True)
    s.write(SENT, week + "\n")
    return 0


def show():
    said = fields()
    print(f"Usage statistics are {'on' if choice() and address() else 'off'}.\n")
    table([(name.capitalize(), [value or "unknown"]) for name, value in said.items()])
    print("\nNo ID or IP address is stored.")
    return 0


def main(words):
    if words == ["show"]:
        return show()
    if words == ["send"]:
        return send()
    if words in (["on"], ["off"]):
        if words == ["on"] and not address():
            return fail("usage statistics are not available in this version")
        choose(words == ["on"])
        print(f"Usage statistics are {words[0]}.")
        return 0
    print("Usage: sula telemetry on|off|show", file=sys.stderr)
    return 2
