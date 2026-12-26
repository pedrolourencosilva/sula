"""The system summary when a terminal opens: a marked block in the files of the shells, where the person has none of their own."""
import os
from pathlib import Path
import pwd
import re

import system as s

FIRST, LAST = "# >>> sula: system summary (taken out by: sula uninstall)", "# <<< sula"
CONFIG = "$HOME/.config/quickshell/sula/system/terminal/fastfetch.jsonc"
# Once for each terminal: not again in a shell inside it, nor in the console, which has no symbols
POSIX = f"""{FIRST}
case $- in *i*)
    if [ "$TERM" != linux ] && [ "$SULA_SUMMARY" != "$(tty)" ] && command -v fastfetch >/dev/null && [ -r "{CONFIG}" ]; then
        export SULA_SUMMARY="$(tty)"
        fastfetch -c "{CONFIG}"
    fi ;;
esac
{LAST}
"""
FISH = f"""{FIRST}
function fish_greeting
    test "$TERM" = linux; and return
    test "$SULA_SUMMARY" = (tty); and return
    command -q fastfetch; and test -r "{CONFIG}"; or return
    set -gx SULA_SUMMARY (tty)
    fastfetch -c "{CONFIG}"
end
{LAST}
"""
OWN = re.compile(r"^(?!\s*#).*\b(fastfetch|neofetch|hyfetch|pfetch|screenfetch|nitch)\b", re.M)
FISH_FILE, SKEL = s.config / "fish/config.fish", Path("/etc/skel")
FILES = {"bash": s.home / ".bashrc", "zsh": s.home / ".zshrc", "fish": FISH_FILE}
MARK = "# turned off by sula: "


def without(text):
    """The text with no block of sula's."""
    return re.sub(re.escape(FIRST) + r"\n.*?" + re.escape(LAST) + r"\n", "", text, flags=re.S)


def calls(file):
    """The lines of a shell's file that show a summary: (the distribution's, the person's)."""
    skel = s.read(SKEL / file.relative_to(s.home)).splitlines()
    lines = [m[0] for m in OWN.finditer(without(s.read(file)))]
    return [line for line in lines if line in skel], [line for line in lines if line not in skel]


def customised():
    """Whether the person made one of their own."""
    own = s.config / "fastfetch"
    if own.is_dir() and any(f.is_file() and s.read(f) != s.read(SKEL / f.relative_to(s.home)) for f in own.glob("config.*")):
        return True
    files = [FILES["bash"], FILES["zsh"], *(s.config / "fish").rglob("*.fish")]
    return any(calls(f)[1] for f in files if f.is_file())


def files():
    """Where the block goes: the shells in use here. One that is a link or cannot be written is left alone."""
    login = Path(pwd.getpwuid(os.getuid()).pw_shell).name
    return [f for shell, f in FILES.items() if (s.writable(f) if f.exists() else shell == login and not f.is_symlink())]


def done(receipt):
    return bool(receipt["blocks"]) and all(FIRST in s.read(f) for f in receipt["blocks"])


def put(receipt):
    for file in files():
        text = s.read(file)
        if FIRST in text:
            continue
        new = not file.exists()
        file.parent.mkdir(parents=True, exist_ok=True)
        receipt["blocks"][str(file)] = new   # first: a cut in between loses nothing
        for line in calls(file)[0]:   # else it would show twice
            receipt["stopped"].append({"file": str(file), "line": line, "mark": MARK})
        receipt.save()
        for line in calls(file)[0]:
            text = text.replace(line, MARK + line, 1)
        block = FISH if file == FISH_FILE else POSIX
        if "p10k-instant-prompt" in text:   # nothing may be written after it
            text = block + text
        else:
            text += ("" if not text or text.endswith("\n") else "\n") + block
        s.write(file, text)


def take_out(receipt):
    left = []
    for file, new in receipt["blocks"].items():
        text = s.read(file)
        if FIRST not in text:
            continue
        if not s.writable(file) or FIRST in without(text):
            left.append(f"Take sula’s lines out of {file}.")
        elif new and not without(text).strip():
            Path(file).unlink()
        else:
            s.write(file, without(text))
    return left
