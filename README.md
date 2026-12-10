# kyma

A small, quiet desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org).

For now it is just a status bar: workspaces, current app, system stats, media, tray, network, sound, battery and clock.

## Running

Needs Quickshell 0.3, NetworkManager, PipeWire, UPower and the SF Pro fonts.

```sh
ln -s "$PWD" ~/.config/quickshell/kyma
qs -c kyma
```

The blur is drawn by Hyprland:

```lua
hl.layer_rule({ match = { namespace = "^(kyma-bar)$" }, blur = true, blur_popups = true, ignore_alpha = 0.1 })
```

## Layout

- `shell.qml`: entry point
- `common/`: the theme and shared pieces
- `bar/`: the status bar

The monitors it shows up on are set in `common/Theme.qml`.

Clicking most items still opens a panel from [Serpantinum](https://github.com/ilyamiro/serpantinum).
