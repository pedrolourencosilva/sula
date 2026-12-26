"""What the installer did here, so that it can be undone. Written after each thing, whole or not at all."""
import hashlib
import json
import os
from pathlib import Path

folder = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "sula"
path = folder / "install.json"


def digest(file):
    return hashlib.sha256(Path(file).read_bytes()).hexdigest()


class Receipt(dict):
    """`files` {path: checksum}, `links` {path: target}, `units` {name: was on}, `packages`, `root` (parts), `stopped`, `blocks` {shell file: made by sula}, `answers`."""

    def __init__(self):
        super().__init__(files={}, links={}, units={}, packages=[], root=[], stopped=[], blocks={}, answers={}, start="")
        self.found = path.exists()
        if self.found:
            self.update(json.loads(path.read_text()))

    def stop(self, what):
        """Written down before it is done: a cut in between loses nothing."""
        if what not in self["stopped"]:
            self["stopped"].append(what)
        self.save()

    def save(self):
        folder.mkdir(parents=True, exist_ok=True)
        new = path.with_suffix(".new")
        new.write_text(json.dumps(self, indent=1) + "\n")
        os.replace(new, path)
        self.found = True
