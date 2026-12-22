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


def data_folders(data):
    return [data, *(Path(d) for d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if d)]


def option(text, section, key):
    """Where a key of an ini file is, as (line, value), and where its section ends. The last one wins."""
    found = end = None
    inside = False
    for number, line in enumerate(text.splitlines()):
        line = line.strip()
        if line.startswith("["):
            inside = line == f"[{section}]"
        if inside and line:
            end = number + 1
            name, equals, value = line.partition("=")
            if equals and name.strip() == key:
                found = number, value.strip()
    return found, end


def with_option(text, section, key, value):
    """The text with one key changed, or taken out with None. Everything else stays as it was."""
    found, end = option(text, section, key)
    lines = text.splitlines(keepends=True)
    if value is not None:
        if found:
            lines[found[0]] = f"{key}={value}\n"
        elif end:
            lines[end - 1] = lines[end - 1].rstrip("\n") + "\n"
            lines.insert(end, f"{key}={value}\n")
        else:
            lines.append(("" if not text or text.endswith("\n") else "\n") + ("\n" if text else "") + f"[{section}]\n{key}={value}\n")
    elif found:
        at = found[0]
        del lines[at]
        # a section left empty goes too, with the blank line before it
        if lines[at - 1].strip() == f"[{section}]" and (at == len(lines) or not lines[at].strip() or lines[at].startswith("[")):
            del lines[at - 1]
            if at > 1 and not lines[at - 2].strip():
                del lines[at - 2]
    return "".join(lines)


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

    # One line in a file of the person's: at the top, where what they wrote below it wins, or last

    def line(self, path, line, last=False):
        text = path.read_text() if path.exists() else None
        if text is not None and line in text.splitlines():
            return
        if str(path) not in self.kept:
            self._keep(str(path), text is not None)
        text = text or ""
        if last and text and not text.endswith("\n"):
            text += "\n"
        write(path, text + line + "\n" if last else line + "\n" + text)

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

    # One key of an ini file

    def option(self, path, section, key, value):
        text = path.read_text() if path.exists() else ""
        found = option(text, section, key)[0]
        found = found and found[1]
        name = f"{path} [{section}] {key}"
        kept = self.kept.get(name)
        if kept is None or found != kept["ours"]:   # the person's: theirs from the start, or changed since
            kept = {"before": found, "existed": path.exists()}
        if kept.get("ours") != value:
            self._keep(name, kept | {"ours": value})
        write(path, with_option(text, section, key, value))

    def given(self, path, section, key):
        """The person's own value, also while sula's is in its place."""
        found = option(path.read_text() if path.exists() else "", section, key)[0]
        kept = self.kept.get(f"{path} [{section}] {key}")
        return kept["before"] if kept and found and found[1] == kept["ours"] else found and found[1]

    def unoption(self, path, section, key):
        name = f"{path} [{section}] {key}"
        kept = self.kept.get(name)
        if kept is None:
            return
        text = path.read_text() if path.exists() else ""
        found = option(text, section, key)[0]
        if found and found[1] == kept["ours"]:
            left = with_option(text, section, key, kept["before"])
            if left or kept["existed"]:
                write(path, left)
            else:
                path.unlink()
        self._forget(name)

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
