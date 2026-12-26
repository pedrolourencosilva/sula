# Setting up by hand

`sula install` does this on Arch Linux and its relatives. On other distributions, or to choose each part yourself, follow the sections you need.

## What it needs

Quickshell 0.3, Hyprland 0.57 and Python 3. Everything else, such as NetworkManager, PipeWire and UPower, only turns on what uses it. Sula has no font of its own: it takes yours.

## Start Sula

Clone it, and link it where Quickshell looks:

```sh
git clone https://github.com/pedrolourencosilva/sula.git ~/.local/share/sula
cd ~/.local/share/sula
mkdir -p ~/.config/quickshell
ln -s "$PWD" ~/.config/quickshell/sula
~/.config/quickshell/sula/scripts/start
```

To start it with Hyprland, add this to `~/.config/hypr/hyprland.lua`:

```lua
hl.on("hyprland.start", function() hl.exec_cmd("~/.config/quickshell/sula/scripts/start") end)
```

Restart it with `scripts/restart`.

`scripts/start` uses less memory than plain `qs -c sula`, and starts Sula again if it crashes, until the third crash in a row.

## Volume and brightness keys

Copy them from [Shortcuts](shortcuts.md#volume-and-brightness-keys). Sula sets most of the other shortcuts itself.

## Password prompts

Sula shows its own prompt when an app needs root, such as to mount a disk. It runs apart from the shell, so a crash cannot take it down.

Only one polkit agent can run per session. Turn off any other first, such as `hyprpolkitagent`:

```sh
systemctl --user disable --now hyprpolkitagent
```

Then, from the folder of Sula:

```sh
mkdir -p ~/.config/systemd/user
cp system/units/sula-polkit.service ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now sula-polkit
```

## Battery charge limit

The battery menu offers a limit on laptops that support one, if you may write to its file. As root, from the folder of Sula, with your user name for `$USER`:

```sh
groupadd --system sula
gpasswd --add "$USER" sula
install -m 644 system/udev/99-sula-charge-limit.rules /etc/udev/rules.d/
udevadm control --reload
udevadm trigger --subsystem-match=power_supply
```

Then log out and back in.

## The rest

- [Lock screen](lock-screen.md#set-it-up-by-hand)
- [Login screen](login-screen.md#set-it-up-by-hand)
- [Bluetooth pairing](bluetooth.md)
