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

The bar shows up on every monitor. To limit it to some, put their names in `~/.config/kyma/screens`, one per line.

## Battery charge limit

The battery menu offers it on laptops that support it, as long as you may write to the file it lives in. One way is a udev rule, such as `/etc/udev/rules.d/99-battery-threshold.rules`:

```
SUBSYSTEM=="power_supply", KERNEL=="BAT*", RUN+="/bin/chgrp battery_ctl /sys$devpath/charge_control_end_threshold", RUN+="/bin/chmod g+w /sys$devpath/charge_control_end_threshold"
```

with your user in a `battery_ctl` group.
