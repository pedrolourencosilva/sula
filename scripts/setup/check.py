"""`sula check`: what is missing or not working, and what to do. It changes nothing."""
from pathlib import Path
import os
import re

import parts
import system as s
from ask import mark

TITLES = {"quickshell": "Quickshell", "hyprland": "Hyprland", "python3": "Python"}


class Report:
    def __init__(self):
        self.runs = True      # false when sula cannot run
        self.packages = []
        self.problems = 0

    def title(self, text):
        print(f"\n{text}")

    def line(self, state, what, note="", command=""):
        """`state`: ok, note (it is not as it should be) or bad (it is missing)."""
        self.problems += state != "ok"
        mark(state, what, note)
        if command:
            print(f"      {command}")

    def needs(self, packages):
        self.packages += [p for p in packages if p not in self.packages and not s.package_here(p)]


def required(r):
    r.title("Requirements")
    for name, wants in s.requirements():
        title, found = TITLES.get(name, name), s.version(name)
        if found is None:
            r.runs = False
            r.line("bad", title, "not installed")
            r.needs(["python" if name == "python3" else name])
        elif wants and found and s.older(found, wants):
            r.runs = False
            r.line("bad", f"{title} {found}", f"{wants} or later required")
        else:
            r.line("ok", f"{title} {found}".strip())


def session(r):
    r.title("Session")
    count = s.sula_running() if s.has("qs") else 0
    if count == 1:
        r.line("ok", "Sula running")
    elif count > 1:
        r.line("note", "Sula", f"running {count} times", "sula restart")
    elif os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        r.line("note", "Sula", "not running", "sula restart")
    else:
        r.line("note", "Sula", "not running, log in to Hyprland to start it")
    if s.starts_with_session():
        r.line("ok", "Starts with Hyprland")
    else:
        r.line("bad", "Does not start with Hyprland", "add this line to ~/.config/hypr/hyprland.lua",
               'hl.on("hyprland.start", function() hl.exec_cmd("~/.config/quickshell/sula/scripts/start") end)')
    if count and (who := s.owner("org.freedesktop.Notifications")):
        if re.search(r"(^|/)(qs|quickshell)\b", who):
            r.line("ok", "Notifications")
        else:
            r.line("note", "Notifications", f"handled by {Path(who.split()[0]).name}")


def programs(r):
    r.title("Features")
    laptop = any(Path("/sys/class/backlight").glob("*"))
    for name, commands, packages in parts.PROGRAMS + (parts.LAPTOP if laptop else []):
        gone = [c for c in commands if not s.has(c)]
        if gone:
            r.line("bad", name, f"{' and '.join(gone)} not installed")
            r.needs(packages)
        elif commands == ["hypridle"] and not s.service("hypridle", True) and "hypridle" not in s.processes():
            r.line("note", name, "hypridle not running", "systemctl --user enable --now hypridle")
        else:
            r.line("ok", name)
    if not s.says("fc-list", ":", "family"):
        r.line("bad", "Text", "no fonts installed")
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
            r.line("note", title, f"{name} not running")
    if s.service("sula-polkit", True) or any(re.search(r"polkit|policykit", p) and p != "polkitd" for p in s.processes()):
        r.line("ok", "Password prompts")
    else:
        r.line("note", "Password prompts", "no polkit agent running")


def login(r):
    if not s.has("sddm"):
        return
    r.title("Login screen")
    theme = Path("/usr/share/sddm/themes/sula")
    if s.login_theme() != "sula":
        print("    Not using the Sula theme")   # a choice, not a problem
    elif not theme.is_dir():
        r.line("bad", "Sula theme", "files not found", "sula install")
    elif not s.same_files(s.root / "system/sddm", theme):
        r.line("note", "Sula theme", "out of date", "sula update")
    else:
        r.line("ok", "Sula theme")


def main():
    print(f"Sula {s.sula_version()}")
    r = Report()
    for part in (required, session, programs, services, login):
        part(r)
    if r.packages:
        print("\nTo install what is missing:")
        command = {"pacman": "sudo pacman -S "}.get(s.distribution())
        print(f"  {command}{' '.join(r.packages)}" if command else f"  {' '.join(r.packages)}   (package names may differ)")
    print("\nNo problems found." if not r.problems else f"\n{r.problems} problem{'s' * (r.problems > 1)} found.")
    return 0 if r.runs else 1
