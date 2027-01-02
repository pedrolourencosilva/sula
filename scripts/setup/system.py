"""What this computer has. It only reads: nothing here changes anything or asks for a password."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import textwrap
import time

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
    return command_line(pid).strip() if pid.isdigit() else ""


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


def instances():
    """[(process, config)] of every Quickshell that runs."""
    said = says("qs", "list", "--all", "--json")
    start = re.search(r"^\[", said, re.M)
    try:
        return [(i["pid"], i["config_path"]) for i in json.loads(said[start.start():])] if start else []
    except (ValueError, KeyError):
        return []


def sula_running():
    """How many of sula's shells run."""
    shell = os.path.realpath(root / "shell.qml")
    return sum(os.path.realpath(config) == shell for _, config in instances())


def command_line(pid):
    return read(f"/proc/{pid}/cmdline").replace("\0", " ")


def parent(pid):
    found = re.search(r"^PPid:\s*(\d+)", read(f"/proc/{pid}/status"), re.M)
    return int(found[1]) if found else 0


def kill(pid, how):
    try:
        os.kill(pid, how)
    except (ProcessLookupError, PermissionError):
        pass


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
    """Whether they work the same: what only changed in a comment does not count."""
    def code(file):
        data = Path(file).read_bytes()
        if Path(file).suffix not in (".qml", ".conf", ".rules", ".desktop"):
            return data
        return [row for row in data.splitlines() if row.strip() and not row.strip().startswith((b"//", b"#"))]
    pairs = [(f, Path(theirs) / f.relative_to(ours)) for f in Path(ours).rglob("*") if f.is_file()] if Path(ours).is_dir() else [(ours, theirs)]
    return all(Path(there).is_file() and code(here) == code(there) for here, there in pairs)


# What follows writes, and only in the person's own files

def writable(file):
    file = Path(file)
    return file.is_file() and not file.is_symlink() and not any(p.is_symlink() for p in file.parents if home in p.parents) and os.access(file, os.W_OK)


def write(file, text):
    """Whole or not at all, with the same permissions."""
    file, new = Path(file), Path(f"{file}.sula-new")
    new.write_text(text)
    if file.exists():
        shutil.copymode(file, new)
    os.replace(new, file)


def backup(file):
    """The file as it was before sula first touched it."""
    copy = Path(f"{file}.before-sula")
    if not copy.exists():
        shutil.copy2(file, copy)


def replace_line(file, old, new):
    """The first line that is exactly `old`; with None it goes away. False when it is not there."""
    if not writable(file):
        return False
    rows = Path(file).read_text().split("\n")
    if old not in rows:
        return False
    at = rows.index(old)
    rows[at:at + 1] = [] if new is None else [new]
    write(file, "\n".join(rows))
    return True


def offered(package):
    """The version the package manager would install; None when it does not know it."""
    found = re.search(r"^Version\s*:\s*(?:\d+:)?([\d.]+)", says("pacman", "-Si", package), re.M)
    return found[1].strip(".") if found else None


def packaged():
    """The version, when a package manager put sula here and updates it; "" for a git clone. The package writes the file."""
    return read(root / "version").strip()


def sula_version():
    return packaged() or (says("git", "-C", str(root), "describe", "--tags", "--always") or "unknown version").removeprefix("v")


def wait(ready, seconds):
    end = time.monotonic() + seconds
    while not ready():
        if time.monotonic() > end:
            return False
        time.sleep(0.3)
    return True


def join(words):
    return words[0] if len(words) == 1 else ", ".join(words[:-1]) + " and " + words[-1]


def wrap(words, width, between=", "):
    return textwrap.wrap(between.join(words), width, break_on_hyphens=False)
