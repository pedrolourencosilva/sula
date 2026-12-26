"""For the test-* here: sula copied to a test's own folder, whole or one piece at a time. A single piece goes to a flat
folder, which has no others to import from."""
import shutil

CODE = ("common", "modules", "options", "pieces", "services", "state")


def found(root, name):
    return next(path for folder in CODE for path in (root / folder).rglob(name))


def copied(root, home, *more):
    for folder in CODE + more:
        shutil.copytree(root / folder, home / folder)


def flattened(source):
    return "\n".join(line for line in source.read_text().split("\n") if not line.startswith("import qs."))


def flat(source, folder):
    (folder / source.name).write_text(flattened(source))
