# Getting started

Sula runs on Hyprland 0.57 or later. The installer is for Arch Linux and its relatives; on other distributions, [set it up by hand](setup.md).

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/pedrolourencosilva/sula/main/scripts/install | sh
```

It shows what it will do and asks before changing anything. Then log out and back in to Hyprland.

## First steps

The first time, a card next to the notifications says where things are, with the shortcuts you have. To see it again, type "Get started" in the launcher.

1. Press `Super + Space` to open the [launcher](launcher.md) and type the name of an app.
2. Press `Super + I`, or click Sula's mark on the bar, to open the [settings](settings.md).
3. Right click the desktop and choose **Edit bar & widgets** to [arrange things your way](widgets.md).

Sula only takes shortcuts that nothing else uses. If one of these does nothing, see [Shortcuts](shortcuts.md).

## Look after it

| Command | What it does |
|---|---|
| `sula check` | Check for problems |
| `sula update` | Update to the latest version |
| `sula rollback` | Go back to the previous version |
| `sula start` | Start Sula |
| `sula stop` | Stop Sula |
| `sula restart` | Restart Sula |
| `sula report` | Report a problem |
| `sula uninstall` | Uninstall Sula and restore the files it changed |

If something does not work, start with `sula check`. For help, ask in [Discussions](https://github.com/pedrolourencosilva/sula/discussions).
