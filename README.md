# sula

**A calm, complete desktop shell.**

https://github.com/user-attachments/assets/78d6d230-fe0b-4abc-93e9-f1b9b3258e0f

Sula brings the parts of a desktop together in one design: the bar, the dock, the launcher, notifications, settings and widgets. It is built with [Quickshell](https://quickshell.org) and runs on [Hyprland](https://hypr.land).

- **One look.** Every part shares the same glass, spacing and motion. Choose Dark, Light, Wallpaper or Liquid.
- **Yours to arrange.** Put the bar and the dock on any side, and drag widgets where you want them.

## Take a look

The same desktop, set up in four ways:

| **Dark** | **Light** |
|:---:|:---:|
| ![Dark, with the control centre open](assets/readme/setup-dark.webp) | ![Light, with a floating bar and the calendar open](assets/readme/setup-light.webp) |
| **Wallpaper** | **Liquid** |
| ![Colours from the wallpaper, with the bar on the left](assets/readme/setup-wallpaper.webp) | ![Liquid, with a floating bar at the bottom and the launcher open](assets/readme/setup-liquid.webp) |

And up close:

| **Launcher** | **Control centre** |
|:---:|:---:|
| ![Searching in the launcher](assets/readme/launcher.webp) | ![The control centre, open from the bar](assets/readme/control-centre.webp) |
| **Settings** | **Window switcher** |
| ![The Appearance page of the settings](assets/readme/settings.webp) | ![The window switcher, with a preview of the chosen window](assets/readme/switcher.webp) |

Drag the bar's modules and the widgets where you want them:

![Editing the bar and the widgets](assets/readme/widgets.webp)

## What is in it

- **Bar:** workspaces, music and lyrics, calendar, network, Bluetooth, sound, battery and the control centre
- **Launcher:** apps, windows, files, settings, sums, unit conversion, emoji and web search
- **Dock and window switcher**
- **Widgets:** clock, calendar, music, system and weather
- **Notifications**, with Do Not Disturb
- **Clipboard history**, with pinned entries
- **Screenshots**, with an editor, and a colour picker
- **Settings** for displays, sound, keyboard, mouse, power and more
- **Wallpapers**, with colours for GTK and Qt apps
- **Lock screen, login screen and password prompts** in the same look

## Install

On Arch Linux and its relatives, with Hyprland 0.57 or later:

```sh
curl -fsSL https://raw.githubusercontent.com/pedrolourencosilva/sula/main/scripts/install | sh
```

It shows what it will do and asks before changing anything. Or step by step, which does the same:

```sh
git clone https://github.com/pedrolourencosilva/sula.git ~/.local/share/sula
git -C ~/.local/share/sula reset --hard v0.3
~/.local/share/sula/scripts/sula install
```

Add `--dry-run` to only see what it would do. On other distributions, [set it up by hand](docs/setup.md).

## Commands

| | |
|---|---|
| `sula check` | Check for problems |
| `sula update` | Update to the latest version |
| `sula rollback` | Go back to the previous version |
| `sula start` | Start Sula |
| `sula stop` | Stop Sula |
| `sula restart` | Restart Sula |
| `sula report` | Report a problem |
| `sula uninstall` | Uninstall Sula and restore the files it changed |

A version is a tag, such as `v0.1`. To get each change as it is made, put `"updateChannel": "main"` in `~/.config/sula/options.json`.

## Documentation

- [Getting started](docs/getting-started.md)
- [Shortcuts](docs/shortcuts.md)
- [Settings](docs/settings.md)
- [Setting up by hand](docs/setup.md): without the installer
- [Privacy](docs/privacy.md): what goes online, and when

[All the documentation](docs/README.md)

## Contributing

Every pull request is welcome: [how to contribute](CONTRIBUTING.md). Ask questions and show your setup in [Discussions](https://github.com/pedrolourencosilva/sula/discussions).

## License

Copyright (C) 2026 Pedro Lourenço Silva. The original sula code is licensed
under the [GNU General Public License, version 3 only](LICENSE).

The [Material Symbols](https://developers.google.com/fonts/docs/material_symbols)
from Google are included as SVG path data in `common/Icons.qml` and are
licensed under the [Apache License 2.0](assets/licenses/Apache-2.0.txt).
The names of emoji and units in `assets/names/` come from [Unicode CLDR](https://cldr.unicode.org/),
under the [Unicode License v3](assets/licenses/Unicode-3.0.txt).
Weather data by [Open-Meteo.com](https://open-meteo.com/), under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
The photographs in `assets/wallpapers/` come from Unsplash, under the [Unsplash License](assets/licenses/Unsplash.txt);
[their authors](assets/wallpapers/README.md).
The sounds of switches and typing come from KDE's [Ocean Sound Theme](https://github.com/KDE/ocean-sound-theme), under
[CC BY-SA 4.0](assets/licenses/CC-BY-SA-4.0.txt); [their author and what changed](assets/sounds/README.md).
