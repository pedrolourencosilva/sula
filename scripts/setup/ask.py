"""Questions in the terminal, and what is said there."""
import os
import sys

# The console has no such symbols. The shape tells them apart, never only a colour
PLAIN = os.environ.get("TERM") in ("linux", "dumb") or "utf" not in (sys.stdout.encoding or "").lower()
MARKS = {"ok": "ok", "note": "! ", "bad": "x "} if PLAIN else {"ok": "✓", "note": "!", "bad": "✗"}


def short(path):
    from pathlib import Path
    text, home = str(path), str(Path.home())
    return "~" + text[len(home):] if text == home or text.startswith(home + "/") else text


def yes(question, default=True):
    while True:
        try:
            said = input(f"{question} [{'Y/n' if default else 'y/N'}] ").strip().lower()
        except EOFError:   # nobody to answer
            print()
            return False
        if said in ("", "y", "yes", "n", "no"):
            return default if not said else said[0] == "y"


def table(rows):
    """[(title, [lines])]: a title in a column of its own, its lines beside it."""
    for title, lines in rows:
        for i, line in enumerate(lines):
            print(f"  {title if i == 0 else '':<16}{line}")


def mark(state, text, note=""):
    print(f"  {MARKS[state]} {text}{f': {note}' if note else ''}")


def fail(problem, *lines):
    """What went wrong, then what to do about it."""
    sys.stdout.flush()
    print(f"error: {problem}", *lines, sep="\n", file=sys.stderr)
    return 1
