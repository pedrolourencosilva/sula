"""Other bars, docks and notification programs: where they start, turning that off, and on again."""
import re

import system as s
from ask import short

NAMES = {"waybar": "Waybar", "hyprpanel": "HyprPanel", "ironbar": "Ironbar", "ashell": "Ashell", "nwg-dock-hyprland": "nwg-dock",
         "nwg-panel": "nwg-panel", "mako": "Mako", "dunst": "Dunst", "swaync": "SwayNC", "fnott": "Fnott"}
MARK = "-- turned off by sula: "


def lines(program):
    """[(file, number, line, whole)]: `whole` when the line starts this program and does nothing else."""
    found = []
    call = r"""hl\.exec_cmd\(\s*["']%s\s*&?\s*["']\s*\)""" % re.escape(program)
    alone = re.compile(r"""^\s*(?:%s|hl\.on\(\s*["']hyprland\.start["']\s*,\s*function\(\)\s*%s;?\s*end\s*\))\s*;?\s*(?:--.*)?$""" % (call, call))
    named = re.compile(r"\b(exec_cmd|exec)\b.*(?<![\w-])%s(?![\w-])" % re.escape(program))
    for file in s.hyprland_files():
        for number, line in enumerate(s.read(file).splitlines(), 1):
            if not line.lstrip().startswith("--") and named.search(line) and "hl.bind" not in line:
                found.append((file, number, line, bool(alone.match(line))))
    return found


def look():
    """{program: {"units": [...], "lines": [...], "runs": bool}} of the ones that start here."""
    running, found = s.processes(), {}
    for program in NAMES:
        units = [program + ".service"] if s.says("systemctl", "--user", "is-enabled", program + ".service") == "enabled" else []
        starts = lines(program)
        if units or starts or program in running:
            found[program] = {"units": units, "lines": starts, "runs": program in running}
    return found


def turn_off(found, receipt):
    """What it could not turn off, to be said."""
    left = []
    for program, where in found.items():
        for unit in where["units"]:
            if s.ok("systemctl", "--user", "disable", unit):
                receipt["stopped"].append({"unit": unit})
                receipt.save()
            else:
                left.append(f"{NAMES[program]}: systemctl --user disable {unit}")
        for file, number, line, whole in where["lines"]:
            if whole and s.writable(file):
                s.backup(file)
                receipt["stopped"].append({"file": str(file), "line": line})   # first: a cut in between loses nothing
                receipt.save()
                s.replace_line(file, line, MARK + line)
            else:
                left.append(f"{NAMES[program]}: line {number} of {short(file)}")
        if not where["units"] and not where["lines"]:
            left.append(f"{NAMES[program]}: Sula did not find what starts it")
    return left


def turn_on(receipt):
    left = []
    for was in receipt["stopped"]:
        if "unit" in was:
            if not s.ok("systemctl", "--user", "enable", was["unit"]):
                left.append(f"systemctl --user enable {was['unit']}")
        elif not s.replace_line(was["file"], was.get("mark", MARK) + was["line"], was["line"]):
            left.append(f"{short(was['file'])}: {was['line'].strip()}")
    return left
