"""Changes to the person's own settings that can be taken back.

The value found before the first change is kept in apps.json. Taking a change back touches only what is
still sula's: anything the person changed since then stays."""
import json
import os
from pathlib import Path
import subprocess
import tempfile


def write(path, text):
    """Writes at once or not at all, through a symlink to the file it names. True when it changed."""
    path = Path(os.path.realpath(path))
    old = path.read_text() if path.exists() else None
    if old == text:
        return False
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("w", dir=path.parent, prefix=".sula-", delete=False) as made:
        made.write(text)
    os.chmod(made.name, path.stat().st_mode & 0o777 if old is not None else 0o644)
    os.replace(made.name, path)
    return True


class Undo:
    def __init__(self, state):
        self.path = state / "apps.json"
        self.kept = json.loads(self.path.read_text()) if self.path.exists() else {}

    def _keep(self, name, value):
        self.kept[name] = value
        write(self.path, json.dumps(self.kept, indent=2) + "\n")   # before the change, never after

    def _forget(self, name):
        self.kept.pop(name, None)
        write(self.path, json.dumps(self.kept, indent=2) + "\n")

    # One line at the top of a file of the person's, so that what they wrote below it wins

    def line(self, path, line):
        text = path.read_text() if path.exists() else None
        if text is not None and line in text.splitlines():
            return
        if str(path) not in self.kept:
            self._keep(str(path), text is not None)
        write(path, line + "\n" + (text or ""))

    def unline(self, path, line):
        existed = self.kept.get(str(path))
        if existed is None:
            return
        if path.exists():
            lines = path.read_text().splitlines(keepends=True)
            left = "".join(l for l in lines if l.strip() != line)
            if left or existed:
                write(path, left)
            else:
                path.unlink()
        self._forget(str(path))

    # GNOME settings: ours(value) says whether a value is one that sula wrote

    def setting(self, schema, key, value, ours):
        found = get(schema, key)
        if found is None:
            return
        if not ours(found) or f"{schema} {key}" not in self.kept:
            self._keep(f"{schema} {key}", found)
        if found != value:
            put(schema, key, value)

    def unset(self, schema, key, ours):
        before = self.kept.get(f"{schema} {key}")
        if before is None:
            return
        found = get(schema, key)
        if found is not None and ours(found):
            put(schema, key, before)
        self._forget(f"{schema} {key}")


def get(schema, key):
    """A text setting, or None where the machine does not have it."""
    try:
        found = subprocess.run(["gsettings", "get", schema, key], capture_output=True, text=True, timeout=10)
    except FileNotFoundError:
        return None
    return found.stdout.strip().strip("'") if found.returncode == 0 else None


def put(schema, key, value):
    subprocess.run(["gsettings", "set", schema, key, value], check=True, timeout=10)
