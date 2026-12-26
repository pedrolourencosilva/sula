"""Questions in the terminal, and what is said there."""
import sys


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
        print("Type y or n.")


def table(rows):
    """[(title, [lines])]: a title in a column of its own, its lines beside it."""
    for title, lines in rows:
        for i, line in enumerate(lines):
            print(f"  {title if i == 0 else '':<22}{line}")


def fail(*lines):
    sys.stdout.flush()
    print(*lines, sep="\n", file=sys.stderr)
    return 1
