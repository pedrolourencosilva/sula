"""`sula check`: what is missing or not working, what is off because of it, and what to do. It changes nothing."""
from pathlib import Path
import os
import re

import parts
import system as s

TITLES = {"quickshell": "Quickshell", "hyprland": "Hyprland", "python3": "Python 3"}


class Report:
    def __init__(self):
        self.runs = True      # false when sula cannot run
        self.packages = []

    def title(self, text):
        print(f"\n{text}")

    def line(self, state, what, note="", command=""):
        """`state` is a word, never only a colour: it is also read aloud and pasted."""
        print(f"  {state:<8} {what}")
        for more in (note, command and f"  {command}"):
            if more:
                print(f"           {more}")

    def needs(self, packages):
        self.packages += [p for p in packages if p not in self.packages and not s.package_here(p)]


def required(r):
    r.title("Needed to run")
    for name, wants in s.requirements():
        title, found = TITLES.get(name, name), s.version(name)
        if found is None:
            r.runs = False
            r.line("missing", title, f"Sula needs {title}{f' {wants} or later' if wants else ''}.")
            r.needs(["python" if name == "python3" else name])
        elif wants and found and s.older(found, wants):
            r.runs = False
            r.line("old", f"{title} {found}", f"Sula needs {wants} or later. Update your system.")
        else:
            r.line("ok", f"{title} {found}".strip())


def session(r):
    r.title("Your session")
    inside = bool(os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"))
    count = s.sula_running() if s.has("qs") else 0
    if count == 1:
        r.line("ok", "Sula is running")
    elif count > 1:
        r.line("note", f"Sula is running {count} times", "To keep only one:", "sula restart")
    elif inside:
        r.line("note", "Sula is not running", "To start it:", "sula restart")
    else:
        r.line("note", "Sula is not running", "Log into Hyprland to use it.")
    if s.starts_with_session():
        r.line("ok", "Starts with Hyprland")
    else:
        r.line("missing", "Does not start with Hyprland", "Add this line to ~/.config/hypr/hyprland.lua:",
               'hl.on("hyprland.start", function() hl.exec_cmd("~/.config/quickshell/sula/scripts/start") end)')
    if count and (who := s.owner("org.freedesktop.Notifications")):
        if re.search(r"(^|/)(qs|quickshell)\b", who):
            r.line("ok", "Notifications")
        else:
            r.line("note", "Notifications", f"{Path(who.split()[0]).name} shows them, not Sula.")


def programs(r):
    r.title("Features")
    laptop = any(Path("/sys/class/backlight").glob("*"))
    for name, commands, packages in parts.PROGRAMS + (parts.LAPTOP if laptop else []):
        gone = [c for c in commands if not s.has(c)]
        if gone:
            r.line("missing", name, f"Needs {' and '.join(gone)}.")
            r.needs(packages)
        else:
            r.line("ok", name)
    if not s.says("fc-list", ":", "family"):
        r.line("missing", "A font", "All text shows as empty boxes.")
        r.needs(["noto-fonts"])


def services(r):
    for name, title, own in parts.SERVICES:
        if name == "bluetooth" and not any(Path("/sys/class/bluetooth").glob("*")):
            continue
        if name == "upower" and not any(Path("/sys/class/power_supply").glob("BAT*")):
            continue
        # The bus starts UPower when somebody asks for it
        if s.service(name, own) or name == "upower" and s.ok("busctl", "--system", "status", "org.freedesktop.UPower"):
            r.line("ok", title)
        else:
            r.line("note", title, f"Needs {name}, which is not running.")
    if s.service("sula-polkit", True):
        r.line("ok", "Password prompts")
    elif agents := sorted(p for p in s.processes() if re.search(r"polkit|policykit", p) and p != "polkitd"):
        r.line("ok", "Password prompts", f"{agents[0]} shows them.")
    else:
        r.line("note", "No password prompts found", "Apps may not be able to ask for your password.")
    if s.has("hypridle") and not s.service("hypridle", True) and "hypridle" not in s.processes():
        r.line("note", "Automatic lock and sleep", "Needs hypridle, which is not running. To start it:",
               "systemctl --user enable --now hypridle")


def login(r):
    if not s.has("sddm"):
        return
    r.title("Login screen")
    theme = Path("/usr/share/sddm/themes/sula")
    if s.login_theme() != "sula":
        r.line("note", "Another login screen", "Sula’s is not in use.")
    elif not theme.is_dir():
        r.line("missing", "Sula’s login screen", "SDDM is set to use it, but its files are not there.")
    elif not s.same_files(s.root / "system/sddm", theme):
        r.line("old", "Sula’s login screen", "It is from another version of Sula.")
    else:
        r.line("ok", "Sula’s login screen")


def main():
    version = s.says("git", "-C", str(s.root), "describe", "--tags", "--always") or "unknown version"
    print(f"Sula {version.removeprefix('v')}")
    r = Report()
    for part in (required, session, programs, services, login):
        part(r)
    if r.packages:
        print("\nTo add what is missing:")
        command = {"pacman": "sudo pacman -S --needed "}.get(s.distribution())
        print(f"  {command}{' '.join(r.packages)}" if command else f"  Install with your package manager (names may differ): {' '.join(r.packages)}")
    print(f"\n{'Sula can run.' if r.runs else 'Sula cannot run yet. See “Needed to run” above.'}")
    return 0 if r.runs else 1
