"""What this computer has. It only reads: nothing here changes anything or asks for a password."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

root = Path(__file__).resolve().parents[2]
home = Path.home()
config = home / ".config"   # as sula itself, which does not follow XDG_CONFIG_HOME


def run(*command, seconds=5):
    """What it says and how it ended; None when it is not here or takes too long. Always in English, to be read."""
    try:
        done = subprocess.run(command, capture_output=True, text=True, errors="replace", timeout=seconds, stdin=subprocess.DEVNULL,
                              env={**os.environ, "LC_ALL": "C.UTF-8"})
    except (OSError, subprocess.TimeoutExpired):
        return None, ""
    return done.returncode, done.stdout


def says(*command):
    return run(*command)[1].strip()


def ok(*command):
    return run(*command)[0] == 0


def read(path):
    try:
        return Path(path).read_text(errors="replace")
    except OSError:
        return ""


def has(program):
    return shutil.which(program) is not None


def older(one, other):   # by numbers: 0.10 comes after 0.9
    a, b = ([int(n) for n in v.strip(".").split(".")] for v in (one, other))
    size = max(len(a), len(b))
    return a + [0] * (size - len(a)) < b + [0] * (size - len(b))


def requirements():
    return [(m[1], m[2] or "") for m in re.finditer(r"^([a-z0-9_-]+)(?: ([0-9][0-9.]*))?$", read(root / "requirements"), re.M)]


def version(name):
    """The version here, "" when it does not say, None when it is not installed."""
    program = {"quickshell": "qs", "hyprland": "Hyprland"}.get(name, name)
    if not has(program):
        return None
    found = re.search(r"\d+\.\d[\d.]*", says(program, "--version"))
    return found[0].strip(".") if found else ""


def distribution():
    """The package manager sula knows here: "pacman" or ""."""
    return "pacman" if has("pacman") else ""


def package_here(name):
    return distribution() == "pacman" and ok("pacman", "-Qq", name)


def service(name, user=False):
    return ok("systemctl", *(["--user"] if user else []), "is-active", "--quiet", name)


def owner(name, system=False):
    """The command line of who has a name on the bus; "" when nobody has."""
    said = says("busctl", "--system" if system else "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus",
                "org.freedesktop.DBus", "GetConnectionUnixProcessID", "s", name)
    pid = said.removeprefix("u ")
    return read(f"/proc/{pid}/cmdline").replace("\0", " ").strip() if pid.isdigit() else ""


def processes():
    """The names of the programs running for this person."""
    names = set()
    for entry in Path("/proc").iterdir():
        try:
            if entry.name.isdigit() and entry.stat().st_uid == os.getuid():
                names.add(Path(os.readlink(entry / "exe")).name)
        except OSError:
            pass
    return names


def sula_running():
    """How many of sula's shells run."""
    said = says("qs", "list", "--all", "--json")
    start = re.search(r"^\[", said, re.M)
    shell = os.path.realpath(root / "shell.qml")
    try:
        return sum(os.path.realpath(i["config_path"]) == shell for i in json.loads(said[start.start():])) if start else 0
    except (ValueError, KeyError):
        return 0


def hyprland_files():
    """Hyprland's config and what else is beside it, which it may load."""
    folder = config / "hypr"
    return sorted(folder.rglob("*.lua")) if folder.is_dir() else []


def starts_with_session():
    line = re.compile(r"^(?!\s*--).*(sula/scripts/start|qs (-c|--config) sula)\b", re.M)
    return any(line.search(read(f)) for f in hyprland_files())


def login_theme():
    """The theme SDDM is told to use. Files are read in its order: a later one wins."""
    theme = ""
    for f in [*sorted(Path("/usr/lib/sddm/sddm.conf.d").glob("*")), *sorted(Path("/etc/sddm.conf.d").glob("*")), Path("/etc/sddm.conf")]:
        section = ""
        for line in read(f).splitlines():
            line = line.strip()
            if line.startswith("["):
                section = line
            elif section == "[Theme]" and (m := re.match(r"Current\s*=\s*(.*)", line)):
                theme = m[1].strip()
    return theme


def same_files(ours, theirs):
    return all((Path(theirs) / f.relative_to(ours)).is_file() and (Path(theirs) / f.relative_to(ours)).read_bytes() == f.read_bytes()
               for f in Path(ours).rglob("*") if f.is_file())
