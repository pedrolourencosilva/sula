"""`sula install`: looks, asks, says what it will do, and only then does it. Run again, it does what is missing."""
import getpass
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys

import clash
import parts
import receipt as record
import system as s
import telemetry
import terminal
from ask import fail, mark, short, table, yes

LINK = s.config / "quickshell/sula"
COMMAND = s.home / ".local/bin/sula"
LUA = s.config / "hypr/hyprland.lua"
START = 'hl.on("hyprland.start", function() hl.exec_cmd("~/.config/quickshell/sula/scripts/start") end) -- added by sula'
UNITS = s.config / "systemd/user"
FONTS = s.home / ".local/share/fonts"
PARTS = ("lock", "prompts", "bluetooth", "terminal", "login")
OPTIONS = """Usage: sula install [options]

Options:
  --dry-run          Show what would be done
  --yes              Do not ask for confirmation
  --without PARTS    Skip parts: lock, prompts, bluetooth, terminal, login
                     (separate them with commas)"""


confirmed = []   # filled by the last yes


def has_command():
    """A package brings its own, in /usr/bin."""
    return bool(s.packaged()) or COMMAND.exists()


def options(words):
    chosen = {"dry": False, "yes": False, "without": set()}
    words = list(words)
    while words:
        word = words.pop(0)
        if word == "--dry-run":
            chosen["dry"] = True
        elif word == "--yes":
            chosen["yes"] = True
        elif word == "--without" and words and set(words[0].split(",")) <= set(PARTS):
            chosen["without"] |= set(words.pop(0).split(","))
        else:
            return None
    return chosen


class Plan:
    """What this computer needs. Making it changes nothing."""

    def __init__(self, receipt, without):
        self.receipt, self.without = receipt, without | set(receipt["answers"].get("without", []))
        self.left = []        # (part, who does it): what stays as it is
        self.packages = []
        self.files = {}       # {where: from}
        self.units = []
        self.root = []
        running = s.processes()
        self.laptop = any(Path("/sys/class/backlight").glob("*"))

        self.need([n if n != "python3" else "python" for n, _ in s.requirements() if s.version(n) is None])
        for name, commands, packages in parts.programs() + (parts.LAPTOP if self.laptop else []):
            if any(not s.has(c) for c in commands) and packages[0] not in ("hyprlock", "hypridle"):
                self.need(packages)
        if not s.says("fc-list", ":", "family"):
            self.need(["noto-fonts"])
        if not s.says("fc-list", ":lang=und-zsye", "family"):   # emoji
            self.need(["noto-fonts-emoji"])
        self.lock = self.look_lock(running)
        self.prompts = self.look_prompts(running)
        self.bluetooth = self.look_bluetooth(running)
        self.terminal = self.look_terminal()
        self.sddm, self.login = self.look_login()
        self.charge = "charge" in receipt["root"] or any(
            os.stat(f).st_gid == 0 for f in Path("/sys/class/power_supply").glob("BAT*/charge_control_end_threshold"))
        if self.charge and "charge" not in receipt["root"]:
            self.root.append("charge")
        self.starts = s.starts_with_session()
        if not self.starts and not s.writable(LUA):
            self.left.append((short(LUA), "not found" if not LUA.exists() else "symlink" if LUA.is_symlink() else "read-only"))
        self.clashes = clash.look()

    def need(self, packages):
        self.packages += [p for p in packages if p not in self.packages and not s.package_here(p)]

    def ours(self, file):
        return str(file) in self.receipt["files"]

    def look_lock(self, running):
        files = {s.config / "hypr" / n: s.root / "system/lock" / n for n in ("hyprlock.conf", "hypridle.conf")}
        if "lock" in self.without:
            return False
        if other := next((p for p in ("swayidle", "stasis") if p in running), None):
            self.left.append(("screen lock", f"{other} is running"))
            return False
        if any(f.exists() and not self.ours(f) for f in files):
            self.left.append(("screen lock", "already configured"))
            return False
        self.need([p for p in ("hyprlock", "hypridle") if not s.has(p)])
        self.files.update(files)
        self.units.append("hypridle.service")
        return True

    def look_prompts(self, running):
        if "prompts" in self.without:
            return False
        unit = UNITS / "sula-polkit.service"
        agent = next((p for p in sorted(running) if ("polkit" in p or "policykit" in p) and p != "polkitd"), None)
        for name in ("hyprpolkitagent", "plasma-polkit-agent"):
            if s.says("systemctl", "--user", "is-enabled", name) == "enabled":
                agent = name
        if (agent or unit.exists()) and not self.ours(unit):
            self.left.append(("password prompts", f"{agent} is set up" if agent else "already configured"))
            return False
        self.need(["polkit"])
        self.files[unit] = s.root / "system/units/sula-polkit.service"
        self.units.append("sula-polkit.service")
        return True

    def look_bluetooth(self, running):
        if "bluetooth" in self.without or not any(Path("/sys/class/bluetooth").glob("*")):
            return False
        unit = UNITS / "sula-bluetooth.service"
        other = next((n for p, n in (("blueman-applet", "Blueman"), ("bt-agent", "bt-agent")) if p in running), None)
        if (other or unit.exists()) and not self.ours(unit):
            self.left.append(("Bluetooth pairing", f"{other} is running" if other else "already configured"))
            return False
        self.need([p for p, c in (("gcc", "cc"), ("pkgconf", "pkg-config")) if not s.has(c)])
        self.files[unit] = s.root / "system/units/sula-bluetooth.service"
        self.units.append("sula-bluetooth.service")
        return True

    def look_terminal(self):
        if "terminal" in self.without:
            return False
        if not self.receipt["blocks"] and terminal.customised():
            self.left.append(("terminal summary", "already configured"))
            return False
        self.need(["fastfetch"])
        self.files[FONTS / "SulaSymbols.ttf"] = s.root / "system/terminal/SulaSymbols.ttf"
        return True

    def look_login(self):
        """Whether SDDM has to be turned on, and whether sula's login screen can be offered."""
        manager = Path("/etc/systemd/system/display-manager.service")
        name = Path(os.path.realpath(manager)).name if manager.exists() else ""
        if "login" in self.without or name not in ("", "sddm.service"):
            return False, False
        # This file wins over the folder sula writes in
        if "Current=" in s.read("/etc/sddm.conf").replace(" ", ""):
            self.left.append(("login screen", "theme set in /etc/sddm.conf"))
            return False, False
        return name == "", True

    def add_login(self):
        self.need(["sddm", "qt6-multimedia"])
        done = "login" in self.receipt["root"] and s.same_files(s.root / "system/sddm", "/usr/share/sddm/themes/sula") and s.login_theme() == "sula"
        if not done:
            self.root += ["login", "sddm"] if self.sddm else ["login"]


    def done(self, unit):
        """Whether a part is in place already."""
        files = [f for f in self.files if f.name == unit or f.parent == s.config / "hypr" and unit == "hypridle.service"]
        return all(f.exists() for f in files) and unit in self.receipt["units"] and s.says("systemctl", "--user", "is-enabled", unit) == "enabled"


def too_old():
    """What is too old here, or would be once installed."""
    old = []
    for name, wants in s.requirements():
        found = s.version(name)
        if found is None:
            found = s.offered("python" if name == "python3" else name)
            if found is None:
                old.append(f"{name} not found in your repositories")
                continue
        if wants and found and s.older(found, wants):
            old.append(f"{name} {wants} or later is required (found {found})")
    return old


def summary(plan, stop):
    sets = [text for on, text in ((plan.lock and not plan.done("hypridle.service"), "screen lock"),
                                  (plan.prompts and not plan.done("sula-polkit.service"), "password prompts"),
                                  (plan.bluetooth and not plan.done("sula-bluetooth.service"), "Bluetooth pairing"),
                                  (plan.terminal and not terminal.done(plan.receipt), "terminal summary"), ("login" in plan.root, "login screen"),
                                  ("charge" in plan.root, "battery charge limit")) if on]
    rows = []
    if plan.packages:
        rows.append((f"Packages ({len(plan.packages)})", s.wrap(plan.packages, 56, " ")))
    if sets:
        rows.append(("Set up", s.wrap(sets, 56)))
    if not plan.starts and s.writable(LUA):
        rows.append(("Edit", [short(LUA)]))
    if stop:
        rows.append(("Disable", s.wrap([clash.NAMES[p] for p in plan.clashes], 56)))
    if plan.left:
        rows.append(("Skip", [f"{part} ({why})" for part, why in plan.left]))
    if [title for title, _ in rows if title != "Skip"]:
        print()
        table(rows)
        return True
    return False


def as_root(plan):
    """True when done; else the error is said."""
    command = ["sh", str(s.root / "scripts/setup/as-root"), "install", getpass.getuser(), *plan.root, "--", *plan.packages]
    if not s.has("sudo"):
        fail("sudo is required", "To go on without it, run this as root and try again:", "  " + " ".join(command))
        return False
    if subprocess.run(["sudo", "-v"]).returncode:
        other = []
        if plan.packages:
            other = ["", "If you cannot use sudo, ask an administrator to run:", "  sudo pacman -S " + " ".join(plan.packages)]
        elif "charge" not in plan.root:
            other = ["", "If you cannot use sudo, skip the login screen:", f"  {short(s.root / 'scripts/sula')} install --without login"]
        fail("sudo failed. No changes were made.", *other)
        return False
    # Written down first: closed halfway, it is still known what came with sula. `charge` only once it works
    receipt, missing = plan.receipt, list(plan.packages)
    before = list(receipt["root"])
    receipt["packages"] += [p for p in missing if p not in receipt["packages"]]
    receipt["root"] += [p for p in plan.root if p not in before and p != "charge"]
    receipt.save()
    was = signal.signal(signal.SIGINT, lambda *_: None)   # Ctrl+C stops the part below, and this one says how far it went
    code = subprocess.run(["sudo", *command]).returncode
    signal.signal(signal.SIGINT, was)
    came = [p for p in missing if s.package_here(p)]
    receipt["packages"] = [p for p in receipt["packages"] if p not in missing or p in came]
    if code == 0:
        receipt["root"] += [p for p in plan.root if p not in receipt["root"]]
    elif len(came) < len(missing):   # it comes after them
        receipt["root"] = before
    receipt.save()
    if code == 0:
        return True
    parts_ = " and ".join(n for p, n in (("login", "login screen"), ("charge", "charge limit")) if p in plan.root)
    why = {10: "could not download packages. Check your connection, or update your system with: sudo pacman -Syu",
           11: "could not install packages", 13: "interrupted", 130: "interrupted", -2: "interrupted"}.get(code, f"could not set up the {parts_}")
    print()
    fail(why, *([f"{len(came)} of {len(missing)} packages were installed."] if came else []), "Run the same command to continue.")
    return False


def put(receipt, where, source):
    where.parent.mkdir(parents=True, exist_ok=True)
    known = receipt["files"].get(str(where))
    if where.exists() and (not known or record.digest(where) != known):
        return   # changed by the person
    receipt["files"][str(where)] = record.digest(source)   # first: cut in between, it is not taken for the person's
    receipt.save()
    new = where.with_name(where.name + ".new")
    shutil.copyfile(source, new)
    os.replace(new, where)


def source(where):
    """The file of sula that this one is a copy of."""
    where = Path(where)
    return {s.config / "hypr": s.root / "system/lock", UNITS: s.root / "system/units",
            FONTS: s.root / "system/terminal"}.get(where.parent, s.root / "none") / where.name


def build_bluetooth():
    built = s.root / "native/build/sula-bluetooth"
    built.parent.mkdir(exist_ok=True)
    flags = s.says("pkg-config", "--cflags", "--libs", "libsystemd").split()
    # Beside its place: the one that runs cannot be written over
    if s.run("cc", "-O2", "-o", f"{built}.new", str(s.root / "native/sula-bluetooth.c"), *flags, seconds=60)[0] != 0:
        return False
    os.replace(f"{built}.new", built)
    return True


def link(receipt, where, target):
    """False when something else is in its place."""
    if where.is_symlink() and os.path.realpath(where) == os.path.realpath(target):
        return True
    if where.exists() or where.is_symlink():
        return False
    where.parent.mkdir(parents=True, exist_ok=True)
    receipt["links"][str(where)] = str(target)
    receipt.save()
    where.symlink_to(target)
    return True


def step(text, worked=True, note=""):
    mark("ok" if worked else "bad", text, note)
    return worked


def in_home(plan):
    receipt = plan.receipt
    print()
    if not link(receipt, LINK, s.root):
        fail(f"{short(LINK)} already exists. Move it and try again.")
        return False
    other = Path(os.environ.get("XDG_CONFIG_HOME") or s.config) / "quickshell/sula"
    if other != LINK:   # where Quickshell looks
        link(receipt, other, s.root)
    step("Sula")
    if not s.packaged() and not link(receipt, COMMAND, s.root / "scripts/sula"):
        step("sula command", False, f"{short(COMMAND)} already exists")
    for where, source in plan.files.items():
        put(receipt, where, source)
    if plan.terminal:
        terminal.put(receipt)
        s.run("fc-cache", str(FONTS), seconds=30)
        step("Terminal summary", terminal.done(receipt), "" if terminal.done(receipt) else "your shell configuration is not writable")
    built = s.root / "native/build/sula-bluetooth"
    if plan.bluetooth and not built.exists():
        if not build_bluetooth():
            plan.units.remove("sula-bluetooth.service")
            step("Bluetooth pairing", False, "build failed")
    s.run("systemctl", "--user", "daemon-reload")
    now = ["--now"] if s.service("graphical-session.target", True) else []
    names = {"hypridle.service": "Screen lock", "sula-polkit.service": "Password prompts", "sula-bluetooth.service": "Bluetooth pairing"}
    for unit in plan.units:
        was = s.says("systemctl", "--user", "is-enabled", unit) == "enabled"
        receipt["units"].setdefault(unit, was)
        receipt.save()
        on = s.ok("systemctl", "--user", "enable", *now, unit)
        step(names[unit], on, "" if on else f"could not enable {unit}. Try again from your desktop session.")
    return True


def start_line(plan):
    """Last, so that a failure before it never leaves a session half set up."""
    if plan.starts:
        return
    if not s.writable(LUA):
        return   # finish says which line to add
    plan.starts = True
    s.backup(LUA)
    plan.receipt["start"] = str(LUA)
    plan.receipt.save()
    text = LUA.read_text()
    s.write(LUA, text + ("" if text.endswith("\n") or not text else "\n") + START + "\n")
    step("Start with Hyprland")


def finish(plan, left):
    if left:
        print("\nCould not disable these. They may conflict with Sula:")
        print(*(f"  {line}" for line in left), sep="\n")
    busy = any(where["runs"] for where in plan.clashes.values())
    inside = bool(os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"))
    running = inside and s.sula_running() > 0
    if inside and not busy and not running:
        s.run("hyprctl", "eval", 'hl.exec_cmd("~/.config/quickshell/sula/scripts/start")')
        running = s.wait(lambda: s.sula_running() > 0, 10)
    print("\nSula is installed." + ("" if running or not plan.starts else " Log out and back in to start it." if inside else " Log in to Hyprland to start it."))
    if not plan.starts:
        print(f"\nTo start it with Hyprland, add this line to {short(LUA)}:\n  {START.removesuffix(' -- added by sula')}")
    command = "sula" if s.packaged() or str(COMMAND.parent) in os.environ.get("PATH", "").split(":") else short(COMMAND)
    print(f"\n  {command} check       Check for problems\n  {command} uninstall   Uninstall Sula")
    return 0


def main(words):
    try:
        return install(words)
    except KeyboardInterrupt:
        print("\n\nInterrupted. Run the same command to continue." if confirmed else "\n\nCancelled.")
        return 130


def install(words):
    chosen = options(words)
    if chosen is None:
        print(OPTIONS, file=sys.stderr)
        return 2
    if os.getuid() == 0:
        return fail("do not run this as root")
    receipt = record.Receipt()
    if (LINK.exists() or LINK.is_symlink()) and not receipt.found:
        return fail("Sula is already installed manually", "Run 'sula check' to check for problems.")
    if s.distribution() != "pacman":
        return fail("only Arch Linux and derivatives are supported")
    if old := too_old():
        return fail("; ".join(old), "Update your system and try again.")

    print(f"Sula {s.sula_version()}")
    plan = Plan(receipt, chosen["without"])
    asks = not chosen["yes"] and not chosen["dry"]
    answers = receipt["answers"]
    if plan.login:
        if "login" not in answers and asks:
            print()
            answers["login"] = yes("Install a graphical login screen (SDDM)?" if plan.sddm else "Use the Sula theme for SDDM, your login screen?")
        if answers.get("login", True):
            plan.add_login()
    stop = False
    if plan.clashes and "stop" not in answers:
        names = [clash.NAMES[p] for p in plan.clashes]
        print(f"\n{s.join(names)} conflict{'s' * (len(names) == 1)} with Sula.")
        stop = yes(f"Disable {'it' if len(names) == 1 else 'them'}?") if asks else True
        answers["stop"] = stop
    # Only the first time: later it is in Settings
    send = telemetry.ask() if asks and not (LINK.exists() and has_command()) else None
    if not summary(plan, stop) and LINK.exists() and has_command():
        print("\nSula is already installed. Nothing to do.")
        return 0
    if chosen["dry"]:
        print("\nDry run. No changes were made.")
        return 0
    if asks and not yes("\nProceed with installation?"):
        print("Cancelled.")
        return 0

    confirmed.append(True)
    if send is not None:
        telemetry.choose(send)
    answers["without"] = sorted(plan.without)
    if (plan.packages or plan.root) and not as_root(plan):
        return 1
    if not in_home(plan):
        return 1
    left = clash.turn_off(plan.clashes, receipt) if stop else []
    start_line(plan)
    receipt.save()
    return finish(plan, left)
