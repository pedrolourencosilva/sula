# Contributing to Sula

Thank you for helping. Every pull request is welcome, whatever its size.

- **Something does not work:** run `sula report`, which opens [the form](https://github.com/pedrolourencosilva/sula/issues/new?template=bug.yml) with your versions filled in.
- **An idea:** [suggest it](https://github.com/pedrolourencosilva/sula/issues/new?template=idea.yml).
- **A question, or your setup to show:** [Discussions](https://github.com/pedrolourencosilva/sula/discussions).

For a large change, or one to how Sula looks, open an idea first. It saves you work if the answer is no.

## Trying your change

Clone your fork and link it as Quickshell's `sula` configuration. If you already have Sula installed, move its link away first.

```sh
ln -s "$PWD" ~/.config/quickshell/sula
~/.config/quickshell/sula/scripts/start
```

`scripts/restart` starts it again after a change. [How the code is laid out](docs/code.md) says where things are.

## Tests

```sh
tests/run              # all of them
tests/run shortcuts    # one, or some
```

They work on copies, so they do not touch your settings. They need a few programs, listed in [the workflow](.github/workflows/tests.yml) that runs them on each pull request. If you fix a bug, add a test that fails without the fix, when it can be tested.

## What to keep in mind

- **Works on any computer.** Do not assume a number of screens, a laptop, a keyboard layout or an app. Hide what the computer cannot do. A fix for a problem that only happens on some computers is welcome: say which, and keep the others working.
- **Costs nothing when idle.** React to changes instead of checking for them, and stop timers and animations when nothing is visible.
- **One look.** Colours, sizes and radii come from `common/Theme.qml`, and what moves uses `common/Spring.qml`. An animation can be reversed halfway.
- **Plain words.** Text is in British English, short, with a capital only at the start.
- **Private.** Nothing new goes online without the person asking for it, and it is listed in [Privacy](docs/privacy.md).

## Commits

One line, in lower case: `type(area): what changes`. The types are `feat`, `fix`, `refactor`, `chore` and `docs`.

```
fix(dock): keep the order after an app closes
```

By contributing, you agree that your work is under the [GPL, version 3 only](LICENSE), like the rest of Sula.
