"""`sula install`: looks, asks, says what it will do, and only then does it. Run again, it does what is missing."""
import getpass
import os
from pathlib import Path
import shutil
import signal
import subprocess

import clash
import parts
import receipt as record
import system as s
import terminal
from ask import fail, short, table, yes

LINK = s.config / "quickshell/sula"
COMMAND = s.home / ".local/bin/sula"
LUA = s.config / "hypr/hyprland.lua"
START = 'hl.on("hyprland.start", function() hl.exec_cmd("~/.config/quickshell/sula/scripts/start") end) -- added by sula'
UNITS = s.config / "systemd/user"
FONTS = s.home / ".local/share/fonts"
PARTS = ("lock", "prompts", "bluetooth", "terminal", "login")
OPTIONS = """Usage: sula install [options]

  --dry-run         Show what would change, then stop
  --yes             Take the usual answers, without asking
  --without PARTS   Leave parts out: lock, prompts, bluetooth, terminal, login
"""


confirmed = []   # filled by the last yes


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
        for name, commands, packages in parts.PROGRAMS + (parts.LAPTOP if self.laptop else []):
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
            self.left.append((short(LUA), "you will be given a line to add" if LUA.exists() else "there is none yet: you will be given its line"))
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
            self.left.append(("Screen lock", f"{other} does it"))
            return False
        if any(f.exists() and not self.ours(f) for f in files):
            self.left.append(("Screen lock", "you have your own settings for it"))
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
            self.left.append(("Password prompts", f"{agent or 'another program'} does it"))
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
            self.left.append(("Bluetooth pairing", f"{other or 'another program'} does it"))
            return False
        self.need([p for p, c in (("gcc", "cc"), ("pkgconf", "pkg-config")) if not s.has(c)])
        self.files[unit] = s.root / "system/units/sula-bluetooth.service"
        self.units.append("sula-bluetooth.service")
        return True

    def look_terminal(self):
        if "terminal" in self.without:
            return False
        if not self.receipt["blocks"] and terminal.customised():
            self.left.append(("Terminal summary", "you have your own"))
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
            self.left.append(("Login screen", "/etc/sddm.conf chooses it"))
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
                old.append(f"{name} is not in your package list. Update your system, then run this again.")
                continue
        if wants and found and s.older(found, wants):
            old.append(f"Sula needs {name} {wants} or later, and yours is {found}. Update your system, then run this again.")
    return old


def summary(plan, stop):
    sets = [text for on, text in ((plan.lock and not plan.done("hypridle.service"), "screen lock after 5 minutes"),
                                  (plan.prompts and not plan.done("sula-polkit.service"), "password prompts for apps"),
                                  (plan.bluetooth and not plan.done("sula-bluetooth.service"), "Bluetooth pairing"),
                                  (plan.terminal and not terminal.done(plan.receipt), "system summary in the terminal"), ("login" in plan.root, "login screen"),
                                  ("charge" in plan.root, "battery charge limit")) if on]
    rows = []
    if plan.packages:
        count = len(plan.packages)
        rows.append((f"Install {count} package{'s' * (count > 1)}", s.wrap(plan.packages, 50)))
    if sets:
        rows.append(("Set up", sets))
    if not plan.starts and s.writable(LUA):
        rows.append(("Add a line to", [short(LUA)]))
    if stop:
        rows.append(("Stop from starting", [clash.NAMES[p] for p in plan.clashes]))
    if plan.left:
        rows.append(("Leave as it is", [f"{part} ({why})" for part, why in plan.left]))
    if [title for title, _ in rows if title != "Leave as it is"]:
        print("\nSula will:")
        table(rows)
        return True
    return False


def as_root(plan):
    """True when done; else the error is said."""
    command = ["sh", str(s.root / "scripts/setup/as-root"), "install", getpass.getuser(), *plan.root, "--", *plan.packages]
    if not s.has("sudo"):
        fail("\nSula needs root for this part, and sudo is not installed. Run this as root, then run the installer again:", "  " + " ".join(command))
        return False
    if subprocess.run(["sudo", "-v"]).returncode:
        fail("\nSula could not use sudo. The reason is above. Nothing on your system has changed.", "To try again, run the same command.")
        if plan.packages:
            fail("If your account cannot use sudo, ask someone whose account can to run this first:", "  sudo pacman -S " + " ".join(plan.packages))
        elif "charge" not in plan.root:
            fail("If your account cannot use sudo, set up the rest without the login screen:", "  " + short(s.root / "scripts/sula") + " install --without login")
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
    why = {10: "Could not download the packages. Check your connection. If it works, update your system first: sudo pacman -Syu",
           11: "Could not install the packages. The reason is above.", 13: "Stopped.", 130: "Stopped.", -2: "Stopped."}.get(code, "Could not set up the login screen or the charge limit. The reason is above.")
    done = f"{len(came)} of {len(missing)} packages installed." if came else "nothing on your system has changed."
    fail(f"\n{why}", f"Done so far: {done}", "To go on from here, run the same command.")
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
    print(f"  {'done' if worked else 'not done':<9} {text}")
    if note:
        print(f"            {note}")
    return worked


def in_home(plan):
    receipt = plan.receipt
    print()
    good = step("Sula in its place", link(receipt, LINK, s.root))
    if not good:
        fail(f"There is something else in {short(LINK)}. Move it, then run the same command.")
        return False
    other = Path(os.environ.get("XDG_CONFIG_HOME") or s.config) / "quickshell/sula"
    if other != LINK:   # where Quickshell looks
        link(receipt, other, s.root)
    named = link(receipt, COMMAND, s.root / "scripts/sula")
    step("The sula command", named, "" if named else f"There is something else in {short(COMMAND)}.")
    for where, source in plan.files.items():
        put(receipt, where, source)
    if plan.terminal:
        terminal.put(receipt)
        s.run("fc-cache", str(FONTS), seconds=30)
        step("System summary in the terminal", terminal.done(receipt), "" if terminal.done(receipt) else "Your shell’s file is a link or cannot be written.")
    built = s.root / "native/build/sula-bluetooth"
    if plan.bluetooth and not built.exists():
        if not build_bluetooth():
            plan.units.remove("sula-bluetooth.service")
            step("Bluetooth pairing", False, "It could not be built. The rest of Sula works without it.")
    s.run("systemctl", "--user", "daemon-reload")
    now = ["--now"] if s.service("graphical-session.target", True) else []
    names = {"hypridle.service": "Screen lock", "sula-polkit.service": "Password prompts", "sula-bluetooth.service": "Bluetooth pairing"}
    for unit in plan.units:
        was = s.says("systemctl", "--user", "is-enabled", unit) == "enabled"
        receipt["units"].setdefault(unit, was)
        receipt.save()
        on = s.ok("systemctl", "--user", "enable", *now, unit)
        step(names[unit], on, "" if on else "It could not be turned on. Run the same command again inside your session.")
    return True


def start_line(plan):
    """Last, so that a failure before it never leaves a session half set up."""
    if plan.starts:
        return
    if not s.writable(LUA):
        step("Starting with Hyprland", False, f"Add this line to {short(LUA)}:\n\n{START.removesuffix(' -- added by sula')}\n")
        return
    plan.starts = True
    s.backup(LUA)
    plan.receipt["start"] = str(LUA)
    plan.receipt.save()
    text = LUA.read_text()
    s.write(LUA, text + ("" if text.endswith("\n") or not text else "\n") + START + "\n")
    step("Starting with Hyprland")


def finish(plan, left):
    if left:
        print("\nThese still start with your session, and may clash with Sula:")
        print(*(f"  {line}" for line in left), sep="\n")
    busy = any(where["runs"] for where in plan.clashes.values())
    inside = bool(os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"))
    running = inside and s.sula_running() > 0
    if inside and not busy and not running:
        s.run("hyprctl", "eval", 'hl.exec_cmd("~/.config/quickshell/sula/scripts/start")')
        running = s.wait(lambda: s.sula_running() > 0, 10)
    print("\nSula is ready.\n")
    print("It is running now, and starts with your session." if running and plan.starts else
          "It is running now. To start it with your session, add the line above." if running else "Log out and back in to start Sula." if inside
          else "Log into Hyprland to start Sula.")
    command = "sula" if str(COMMAND.parent) in os.environ.get("PATH", "").split(":") else short(COMMAND)
    print(f"\nCheck your setup   {command} check\nUninstall          {command} uninstall")
    return 0


def main(words):
    try:
        return install(words)
    except KeyboardInterrupt:
        return fail("\n\nStopped. To go on from here, run the same command." if confirmed else "\n\nStopped. Nothing was changed.") and 130


def install(words):
    chosen = options(words)
    if chosen is None:
        return fail(OPTIONS.rstrip()) + 1
    if os.getuid() == 0:
        return fail("Run this as yourself, not as root. Sula asks for your password when it needs it.")
    receipt = record.Receipt()
    if (LINK.exists() or LINK.is_symlink()) and not receipt.found:
        return fail("Sula is already set up here, but not by this installer, so nothing was changed.", "To look for problems, run: sula check")
    if s.distribution() != "pacman":
        return fail("The installer only knows Arch Linux and its relatives for now. Nothing was changed.")
    if old := too_old():
        return fail(*old, "Nothing was changed.")

    print(f"Sula {s.sula_version()}\n\nNothing changes until you confirm.")
    plan = Plan(receipt, chosen["without"])
    asks = not chosen["yes"] and not chosen["dry"]
    answers = receipt["answers"]
    if plan.login:
        if "login" not in answers and asks:
            print()
            answers["login"] = yes("Use Sula’s login screen?")
        if answers.get("login", True):
            plan.add_login()
    stop = False
    if plan.clashes and "stop" not in answers:
        names = [clash.NAMES[p] for p in plan.clashes]
        them = "it" if len(names) == 1 else "them"
        print(f"\n{s.join(names)} would clash with Sula.")
        stop = yes(f"Stop {them} from starting? {'It stays' if them == 'it' else 'They stay'} installed.") if asks else True
        answers["stop"] = stop
    if not summary(plan, stop) and LINK.exists() and COMMAND.exists():
        print("\nEverything is already set up.")
        return 0
    if chosen["dry"]:
        print("\nNothing was changed.")
        return 0
    if plan.packages or plan.root:
        print("\nYou will be asked for your password once.")
    if asks and not yes("\nContinue?" if not (plan.packages or plan.root) else "Continue?"):
        print("Nothing was changed.")
        return 0

    confirmed.append(True)
    answers["without"] = sorted(plan.without)
    if (plan.packages or plan.root) and not as_root(plan):
        return 1
    if not in_home(plan):
        return 1
    left = clash.turn_off(plan.clashes, receipt) if stop else []
    start_line(plan)
    receipt.save()
    return finish(plan, left)
