"""zathura: only the frame round the document (Pedro, 2026-12-22). The page keeps its colours.

sula's line goes at the end of zathurarc, as the last value wins there. How see-through each background
is stays the person's: it is read from their own files and kept in sula's colours."""
import re
import shutil
import subprocess

from palette import INKS, readable, rgb
from undo import write

NAME = "zathura"
FILE = "sula-apps"
LINE = f"include {FILE}"


def available():
    return shutil.which("zathura") is not None


def colors(p):
    red, _, yellow = (readable(ink, p) for ink in INKS[p.light][:3])
    pairs = {"default": (p.bars, p.text), "statusbar": (p.bars, p.text), "inputbar": (p.raised, p.text),
             "notification": (p.raised, p.text), "notification-error": (p.content, red),
             "notification-warning": (p.content, yellow), "completion": (p.raised, p.text),
             "completion-group": (p.raised, p.dimmed), "completion-highlight": (p.selected, p.text),
             "index": (p.content, p.text), "index-active": (p.selected, p.text)}
    return {f"{name}-{part}": color for name, pair in pairs.items() for part, color in zip(("bg", "fg"), pair)}


def opacities(path, seen=()):
    """The alpha of each colour the person has written, in zathurarc and in what it includes."""
    found = {}
    if path in seen or path.name == FILE or not path.is_file():
        return found
    for line in path.read_text().splitlines():
        if include := re.match(r"\s*include\s+[\"']?(.+?)[\"']?\s*$", line):
            found |= opacities(path.parent / include[1], (*seen, path))
        elif color := re.match(r"\s*set\s+([a-z-]+-bg)\s+(.*)", line):
            alpha = re.search(r"rgba\(.*,\s*([\d.]+)\s*\)", color[2])
            found[color[1]] = alpha[1] if alpha else None
    return found


def apply(p, dark, undo, config, data):
    config = config / "zathura"
    given = opacities(config / "zathurarc")
    text = "# Written by sula: changes here are lost.\n"
    for name, color in colors(p).items():
        if given.get(name):
            color = "rgba(%d,%d,%d,%s)" % (*(round(255 * part) for part in rgb(color)), given[name])
        text += f'set {name} "{color}"\n'
    changed = write(config / FILE, text)
    undo.line(config / "zathurarc", LINE, last=True)
    if changed:
        reload()


def restore(undo, config, data):
    undo.unline(config / "zathura/zathurarc", LINE)
    if (config / "zathura" / FILE).exists():
        (config / "zathura" / FILE).unlink()
        reload()   # back to the person's colours; where they have none, when it opens again


def reload():
    """Documents that are open follow too: each one answers on the session bus."""
    def call(name, path, method):
        return subprocess.run(["gdbus", "call", "--session", "--timeout", "2", "--dest", name, "--object-path", path,
                               "--method", method], capture_output=True, text=True).stdout
    try:
        names = call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus.ListNames")
        for name in re.findall(r"org\.pwmt\.zathura\.PID-\d+", names):
            call(name, "/org/pwmt/zathura", "org.pwmt.zathura.SourceConfig")
    except FileNotFoundError:   # no gdbus: they follow when they open again
        pass
