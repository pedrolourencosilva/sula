"""`sula update` and `sula rollback`, and what the About page asks for (--json): one way to look for a version and to change to it.

A version is a tag such as v0.2 on main. With "updateChannel": "main" in options.json, each commit is one."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

import receipt as record
import system as s
from ask import fail, short, yes

NOTES = record.folder / "update.json"   # `previous`: the commit before the last update; `skipped`: the one left with a rollback
THEME = Path("/usr/share/sddm/themes/sula")
RULE = Path("/etc/udev/rules.d/99-sula-charge-limit.rules")
TITLES = {"quickshell": "Quickshell", "hyprland": "Hyprland", "python3": "Python"}


def git(*words, seconds=5):
    """What it says; None when it fails. It never asks for anything."""
    try:
        done = subprocess.run(["git", "-C", str(s.root), *words], capture_output=True, text=True, timeout=seconds, stdin=subprocess.DEVNULL,
                              env={**os.environ, "LC_ALL": "C.UTF-8", "GIT_TERMINAL_PROMPT": "0",
                                   "GIT_SSH_COMMAND": "ssh -o BatchMode=yes -o ConnectTimeout=5"})
    except (OSError, subprocess.TimeoutExpired):
        return None
    return done.stdout.strip() if done.returncode == 0 else None


def notes():
    try:
        return json.loads(NOTES.read_text())
    except (OSError, ValueError):
        return {}


def note(**changes):
    now = {k: v for k, v in {**notes(), **changes}.items() if v}
    NOTES.parent.mkdir(parents=True, exist_ok=True)
    s.write(NOTES, json.dumps(now) + "\n")


def every_commit():
    try:
        return json.loads(s.read(s.config / "sula/options.json")).get("updateChannel") == "main"
    except (ValueError, AttributeError):
        return False


def name(commit):
    return (git("describe", "--tags", "--exact-match", "--match", "v[0-9]*", commit) or "").removeprefix("v")


def look():
    """{"error", "count", "target", "version"}: how many changes there are to bring in, and up to where."""
    head = None if s.packaged() else git("rev-parse", "--verify", "HEAD^{commit}")
    if not head or git("symbolic-ref", "--short", "HEAD") != "main" or git("remote", "get-url", "origin") is None:
        return {"error": "local"}
    if git("fetch", "--quiet", "--tags", "origin", "main", seconds=20) is None:
        return {"error": "query"}
    target = "origin/main"
    if not every_commit():
        tags = git("tag", "--merged", "origin/main", "--sort=-version:refname", "--list", "v[0-9]*")
        target = tags.splitlines()[0] if tags else "HEAD"   # no version yet
    target = git("rev-parse", "--verify", target + "^{commit}")
    count = git("rev-list", "--count", f"HEAD..{target}") if target else None
    if count is None:
        return {"error": "query"}
    if target == notes().get("skipped"):
        count = 0
    return {"error": "", "count": int(count), "target": target, "version": name(target) if int(count) else ""}


def missing(target):
    """What that version needs and is not here, as it is said."""
    wants = re.finditer(r"^([a-z0-9_-]+)(?: ([0-9][0-9.]*))?$", git("show", f"{target}:requirements") or "", re.M)
    gone = []
    for need in wants:
        found = s.version(need[1])
        if found is None or need[2] and found and s.older(found, need[2]):
            gone.append(TITLES.get(need[1], need[1]) + (f" {need[2]} or later" if need[2] else ""))
    return gone


def change(found):
    """Brings in what `look` found: "" or why not. It never touches changes of the person's own."""
    if gone := missing(found["target"]):
        return "requirements", gone
    before = git("rev-parse", "HEAD")
    if git("merge", "--ff-only", "--quiet", found["target"], seconds=20) is None:
        return "merge", []
    note(previous=before, skipped=None)
    renew()
    return "", []


def renew():
    """What sula put outside its folder, as this version has it. By the program of the version that is there now."""
    subprocess.run([sys.executable, str(s.root / "scripts/sula"), "update", "--renew"], stdin=subprocess.DEVNULL)


def renew_here():
    import install
    receipt = record.Receipt()
    changed = []
    for where, known in list(receipt["files"].items()):
        source = install.source(where)
        if source and source.is_file() and Path(where).is_file() and record.digest(where) == known != record.digest(source):
            shutil.copyfile(source, where)
            receipt["files"][where] = record.digest(where)
            receipt.save()
            changed.append(Path(where).name)
    built, code = s.root / "native/build/sula-bluetooth", s.root / "native/sula-bluetooth.c"
    if built.is_file() and code.stat().st_mtime > built.stat().st_mtime and install.build_bluetooth():
        changed.append("sula-bluetooth.service")
    if any(n.endswith(".service") for n in changed):
        s.run("systemctl", "--user", "daemon-reload")
    for unit in changed:
        if unit.endswith(".service"):
            s.run("systemctl", "--user", "try-restart", unit)
    if "hypridle.conf" in changed:
        s.run("systemctl", "--user", "try-restart", "hypridle.service")


def left():
    """The parts in the system that are of another version. Found by comparing, so it is never wrong for long."""
    parts = []
    if THEME.is_dir() and not s.same_files(s.root / "system/sddm", THEME):
        parts.append("login")
    if RULE.is_file() and not s.same_files(s.root / "system/udev" / RULE.name, RULE):
        parts.append("charge")
    return parts


def renew_left(ask):
    """`ask`: "sudo" in a terminal, "pkexec" from the shell."""
    parts = left()
    return not parts or subprocess.run([ask, "sh", str(s.root / "scripts/setup/as-root"), "renew", *parts]).returncode == 0


def restart():
    subprocess.run([str(s.root / "scripts/restart")])


PARTS = {"login": "login screen", "charge": "battery charge limit"}


def called(commit):
    return name(commit) or commit[:7]


def renew_root():
    if parts := [PARTS[p] for p in left()]:
        print(f"Updating the {s.join(parts)}...", flush=True)
        if not renew_left("sudo"):
            return fail(f"could not update the {s.join(parts)}", "Run 'sula update' to try again.")
    return 0


def update():
    if s.packaged():   # only what the package cannot reach: the person's files, and what was copied into the system
        renew_here()
        code = renew_root()
        print(f"This is Sula {s.packaged()}. New versions come with your system updates.")
        return code
    print("Checking for updates...", flush=True)
    found = look()
    if found["error"]:
        return fail("could not check for updates. Check your connection and try again.") if found["error"] == "query" else fail(
            "this copy of Sula cannot update itself", "Update it the way you installed it.")
    if found["count"]:
        before = git("rev-parse", "HEAD")
        why, gone = change(found)
        if why == "requirements":
            return fail(f"{s.join(gone)} {'is' if len(gone) == 1 else 'are'} required", "Update your system and try again.")
        if why:
            return fail(f"could not update. Check for local changes in {short(s.root)}")
        print(f"Updated Sula from {called(before)} to {s.sula_version()}.")
    else:
        print(f"Sula is up to date ({s.sula_version()}).")
    renew_root()
    if found["count"]:
        if s.sula_running():
            restart()
        print("\n  sula rollback   Go back to the previous version")
    return 0


def rollback():
    if s.packaged():
        return fail("this copy of Sula was installed as a package", "Install the previous version with your package manager.")
    before = notes().get("previous")
    if not before or git("cat-file", "-e", before) is None:
        return fail("no previous version to go back to")
    if git("status", "--porcelain", "--untracked-files=no") != "" or git("merge-base", "--is-ancestor", "HEAD", "origin/main") is None:
        return fail(f"local changes in {short(s.root)} would be lost")
    if not yes(f"Roll back to Sula {called(before)}?"):
        print("Cancelled.")
        return 0
    now = git("rev-parse", "HEAD")
    if git("merge-base", "--is-ancestor", before, "HEAD") is None or git("reset", "--quiet", "--hard", before, seconds=20) is None:
        return fail("could not roll back")
    note(previous=None, skipped=now)
    renew()
    print(f"Rolled back to Sula {called(before)}. Updates will skip {called(now)}.")
    if s.sula_running():
        restart()
    return 0


def main(words):
    if words == ["rollback"]:
        return rollback()
    if words == ["update"]:
        return update()
    if words == ["update", "--renew"]:
        renew_here()
        return 0
    # For the About page
    if words == ["update", "--json"]:
        print(json.dumps({**look(), "left": left(), "current": s.packaged() or name("HEAD"), "head": git("rev-parse", "HEAD") or ""}))
        return 0
    if len(words) == 3 and words[:2] == ["update", "--install"] and re.fullmatch("[0-9a-f]{40}", words[2]):
        why, gone = change({"target": words[2]})
        print(json.dumps({"error": why, "missing": gone, "left": [] if why else left()}))
        return 0
    if words == ["update", "--left"]:
        return 0 if renew_left("pkexec") else 1
    print(f"Usage: sula {words[0]}", file=sys.stderr)
    return 2
