"""For the test-* here: a piece of sula copied to a test's own folder, which is flat and has no others to import from."""


def flattened(source):
    return "\n".join(line for line in source.read_text().split("\n") if not line.startswith("import qs."))


def flat(source, folder):
    (folder / source.name).write_text(flattened(source))
