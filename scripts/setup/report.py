"""`sula report`: what a report of a problem needs, shown first. It opens a filled-in form on GitHub, which the person sends."""
import os
import re
import subprocess
import sys
import time
import urllib.parse

import system as s
import telemetry
from ask import fail, yes

NEW = "https://github.com/pedrolourencosilva/sula/issues/new"
FRAMES = 12


def clean(text):
    """Nothing in it that says who the person is."""
    for word, instead in ((str(s.home), "~"), (os.environ.get("USER", ""), "user"), (os.uname().nodename, "computer")):
        if len(word) > 2:
            text = re.sub(rf"(?<![\w-]){re.escape(word)}(?![\w-])", instead, text)
    return text


def graphics():
    names = []
    for block in s.says("lspci", "-vmm").split("\n\n"):
        said = dict(row.split(":\t", 1) for row in block.splitlines() if ":\t" in row)
        if re.search("VGA|3D|Display", said.get("Class", "")):
            names.append(f"{said.get('Vendor', '')} {said.get('Device', '')}".strip())
    return names or [telemetry.brands()]


def stack():
    """(when, where it was) of the last crash the system kept. Only names of functions and libraries: never the memory of the shell."""
    said = s.run("coredumpctl", "info", "--no-pager", "-1", "COREDUMP_CMDLINE=qs -c sula", seconds=15)[1]
    when = re.search(r"^\s*Timestamp: \w+ (\d{4}-\d\d-\d\d \d\d:\d\d)", said, re.M)
    first = said.split("Stack trace of thread", 2)
    rows = re.findall(r"^\s*#\d+\s+0x[0-9a-f]+ (\S+) \((?:\S*/)?([^\s/()]+)", first[1] if len(first) > 1 else "", re.M)
    rows = [f"{name} ({library})" for name, library in rows][:FRAMES]
    if rows and s.has("c++filt"):
        done = subprocess.run(["c++filt"], input="\n".join(rows), capture_output=True, text=True)
        rows = done.stdout.splitlines() if done.returncode == 0 else rows
    return when[1] if when else "", [row[:160] for row in rows]


def text():
    rows = [("Sula", s.sula_version()), ("Hyprland", s.version("hyprland") or "unknown"), ("Quickshell", s.version("quickshell") or "unknown")]
    rows += [("Graphics", name) for name in graphics()]
    when, frames = stack()
    known = telemetry.crashes()
    last = time.strftime("%Y-%m-%d %H:%M", time.localtime(known[-1][0])) if known else ""
    if last > when:   # the system kept nothing of it
        when, frames = last, []
    rows.append(("Last crash", when or "none"))
    return clean("\n".join([f"{name:<12}{value}" for name, value in rows] + [f"  {row}" for row in frames]))


def form(details):
    body = f"What happened?\n\n\nWhat were you doing before it happened?\n\n\n```\n{details}\n```\n"
    return NEW + "?" + urllib.parse.urlencode({"body": body}, quote_via=urllib.parse.quote)


def open_form(details):
    link = form(details)
    if (os.environ.get("WAYLAND_DISPLAY") or os.environ.get("DISPLAY")) and s.has("xdg-open") and s.run("xdg-open", link, seconds=20)[0] == 0:
        return 0
    return fail("could not open the browser", "Open this address:", f"  {link}")


def main(words):
    if words == ["--open"]:   # About: the form shows the text
        return open_form(text())
    if words:
        print("Usage: sula report", file=sys.stderr)
        return 2
    details = text()
    print(details)
    return open_form(details) if yes("\nOpen a public issue on GitHub?", default=False) else 0
