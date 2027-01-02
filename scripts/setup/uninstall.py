"""`sula uninstall`: undoes what the receipt says was done, and nothing else."""
import getpass
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys

import clash
import install
import receipt as record
import system as s
import terminal
from ask import fail, short, yes


def end_sula():
    """Its programs, and what would start them again. Killed, as in scripts/restart: Quickshell comes back from anything else."""
    for pid, config in s.instances():
        if Path(os.path.realpath(config)).is_relative_to(s.root):
            parent = s.parent(pid)
            if "scripts/start" in s.command_line(parent):
                s.kill(parent, signal.SIGKILL)
            s.kill(pid, signal.SIGKILL)


def own_clone():
    """Why the folder of sula stays; "" when it goes."""
    if s.packaged():
        return "installed as a package"
    if s.root != s.home / ".local/share/sula":
        return "custom location"
    if s.says("git", "-C", str(s.root), "status", "--porcelain"):
        return "local changes"
    if s.says("git", "-C", str(s.root), "log", "--branches", "--not", "--remotes", "--oneline"):
        return "local commits"
    return ""


def main(words):
    if words:
        return print("Usage: sula uninstall", file=sys.stderr) or 2
    if os.getuid() == 0:
        return fail("do not run this as root")
    receipt = record.Receipt()
    if not receipt.found:
        return fail("Sula was not installed with 'sula install'", "Remove it the way you installed it.")
    keeps = own_clone()
    print("This will remove Sula and its settings, and restore the files it changed.")
    if receipt["packages"]:
        print("Installed packages will be kept.")
    if not yes("\nUninstall Sula?", default=False):
        print("Cancelled.")
        return 0

    if receipt["root"]:   # first: refused, everything is still in place
        command = ["sh", str(s.root / "scripts/setup/as-root"), "remove", getpass.getuser(), *receipt["root"]]
        if subprocess.run(["sudo", *command] if s.has("sudo") else ["su", "-c", " ".join(command)]).returncode:
            return fail("sudo failed. Sula was not removed.")
        receipt["root"] = []
        receipt.save()
    left = []
    # The colours of other apps, while sula still knows what they were
    (s.config / "sula/app-themes.json").unlink(missing_ok=True)
    if s.run(str(s.root / "system/apps/sync"), seconds=30)[0]:
        left.append("colours of other apps")
    for unit, was in receipt["units"].items():
        if not was:
            s.run("systemctl", "--user", "disable", "--now", unit)
    for file, digest in receipt["files"].items():
        if Path(file).is_file():
            if record.digest(file) == digest:
                Path(file).unlink()
            else:
                left.append(f"{short(file)} (modified)")
    s.run("systemctl", "--user", "daemon-reload")
    if receipt["start"] and not s.replace_line(receipt["start"], install.START, None) and s.starts_with_session():
        left.append(f"the line that starts Sula in {short(receipt['start'])}")
    left += terminal.take_out(receipt)
    lost = clash.turn_on(receipt)
    for file in {receipt["start"], *(was["file"] for was in receipt["stopped"] if "file" in was)} - {""}:
        copy = Path(f"{file}.before-sula")
        if copy.is_file() and s.read(copy) == s.read(file):   # nothing in it that is not in the file
            copy.unlink()
    end_sula()
    if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        s.run("hyprctl", "reload")   # forgets sula's shortcuts and rules
    for link, target in receipt["links"].items():
        if Path(link).is_symlink() and os.path.realpath(link) == os.path.realpath(target):
            Path(link).unlink()
    packages = [p for p in receipt["packages"] if s.package_here(p)]
    cache = Path(os.environ.get("XDG_CACHE_HOME") or s.home / ".cache") / "sula"
    for folder in {s.config / "sula", s.home / ".cache/sula", cache, record.folder}:   # the receipt goes with the last ones
        if folder.is_dir() and not folder.is_symlink():
            shutil.rmtree(folder, ignore_errors=True)
    if keeps and not s.packaged():
        left.append(f"{short(s.root)} ({keeps})")
    elif not keeps:
        shutil.rmtree(s.root, ignore_errors=True)

    print("\nSula is uninstalled.")
    for title, lines in (("Not removed:", left), ("Could not restore:", lost)):
        if lines:
            print(f"\n{title}")
            print(*(f"  {line}" for line in lines), sep="\n")
    if s.packaged():
        print("\nTo remove the package too:\n  sudo pacman -Rs sula")
    if packages:
        print("\nTo remove the packages it installed:\n  sudo pacman -Rs " + " ".join(packages))
    return 0
