# kyma

A small, quiet desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org).

For now it is just a status bar: workspaces, current app, system stats, media, tray, network, sound, battery, control centre and clock.

## Running

Needs Quickshell 0.3, NetworkManager, PipeWire, UPower and the SF Pro fonts.

```sh
ln -s "$PWD" ~/.config/quickshell/kyma
qs -c kyma
```

The blur is drawn by Hyprland:

```lua
hl.layer_rule({ match = { namespace = "^(kyma-bar)$" }, blur = true, blur_popups = true, ignore_alpha = 0.1, xray = true })
hl.layer_rule({ match = { namespace = "^(kyma-menu)$" }, blur = true, blur_popups = true, ignore_alpha = 0.35, xray = true, no_anim = true })
```

## Layout

- `shell.qml`: entry point
- `common/`: the theme and shared pieces
- `bar/`: the status bar

The monitors it shows up on are set in `common/Theme.qml`.

Sound, media, calendar, network, battery and the control centre have their own menus. The other items still open panels from [Serpantinum](https://github.com/ilyamiro/serpantinum), as does right-clicking the sound; without it, those clicks do nothing.
