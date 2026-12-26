# Setting up by hand

`sula install` does this on Arch Linux and its relatives. On other distributions, or to choose each part yourself, follow the sections you need.

## Running

Needs Quickshell 0.3, Hyprland 0.57 and Python 3 (listed in `requirements`, which an update checks). What else it uses, such as NetworkManager, PipeWire and UPower, only turns on what needs it. It has no font of its own: it takes yours.

```sh
ln -s "$PWD" ~/.config/quickshell/sula
~/.config/quickshell/sula/scripts/start
```

`scripts/start` tunes jemalloc (about 12 MB less) and turns transparent huge pages off for sula
(`scripts/no-hugepages`: with THP `always`, it measured 287 MB of anonymous memory against 154). It also starts
sula again if it crashes, until the third crash in a row. Plain `qs -c sula` works too, without any of that. Start it the same way from Hyprland, and restart it with `scripts/restart`:

```lua
hl.on("hyprland.start", function() hl.exec_cmd("~/.config/quickshell/sula/scripts/start") end)
```

## Volume and brightness keys

Hyprland changes the level and tells sula to show it, so the keys also work without sula. With brightnessctl installed, in Lua:

```lua
local function level(key, command, popup, repeating)
    local options = { locked = true, repeating = repeating }
    hl.bind(key, hl.dsp.exec_cmd(command), options)
    hl.bind(key, hl.dsp.global("sula:" .. popup), options)
end
level("XF86AudioRaiseVolume", "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+", "volume", true)
level("XF86AudioLowerVolume", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", "volume", true)
level("XF86AudioMute", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", "volume", false)
level("XF86AudioMicMute", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", "microphone", false)
level("XF86MonBrightnessUp", "brightnessctl -q -c backlight set 5%+", "brightness", true)
level("XF86MonBrightnessDown", "brightnessctl -q -c backlight set 5%-", "brightness", true)
-- Caps Lock: the key itself, whatever it is held with
hl.bind("code:66", hl.dsp.global("sula:capslock"), { non_consuming = true, ignore_mods = true })
```

## Lock screen

The lock is [hyprlock](https://wiki.hypr.land/Hypr-Ecosystem/hyprlock/), started by [hypridle](https://wiki.hypr.land/Hypr-Ecosystem/hypridle/). `system/lock/` has both configs, in sula's look: the time in the middle, the wallpaper sula has chosen, blurred, and the password field. A fingerprint works too, through fprintd; its icon, from a Nerd Font, shows only when there is a reader. Copy them in place:

```sh
cp system/lock/hyprlock.conf system/lock/hypridle.conf ~/.config/hypr/
systemctl --user enable --now hypridle
```

hypridle dims the laptop's screen after 2.5 minutes, locks after 5, turns the screens off after 7.5 and suspends after 10. Video and games keep it awake by themselves; so does music, through sula. Every lock goes through `loginctl lock-session`, so bind that to a key:

```lua
hl.bind("SUPER + SHIFT + L", hl.dsp.exec_cmd("loginctl lock-session"))
```

So that a crash of hyprlock can be recovered by starting it again, set `misc.allow_session_lock_restore = true` in Hyprland.

## Login screen

`system/sddm/` is a theme for [SDDM](https://github.com/sddm/sddm) with the look of the lock screen, so logging in and unlocking feel like the same thing: the time, the name of the last person (click it to change to another one, when there are more), the password field, and buttons to turn the computer off or restart it. It logs into the last session used. The greeter cannot read your home, so sula writes a small, blurred copy of your wallpaper to `/var/lib/sula/<your user>` when you choose one, if that folder exists and is yours. Each person has their own, and the login shows the wallpaper of the person chosen. Once, as root (`$USER` being you; for another person who uses sula, their user name):

```sh
install -d /usr/share/sddm/themes/sula
cp -r system/sddm/. /usr/share/sddm/themes/sula/
install -d -o "$USER" -m 755 "/var/lib/sula/$USER"
```

Then set `Current=sula` under `[Theme]` in a file of `/etc/sddm.conf.d/` (SDDM reads every file there, backups too) and restart. Try it first without logging out:

```sh
sddm-greeter-qt6 --test-mode --theme sddm
```

## Password prompts and Bluetooth pairing

Both run apart from sula, so a crash of sula cannot take them down.

The password prompt (when an app needs root, such as mounting a disk) is sula's own, `polkit.qml`, in a process of its own. Only one polkit agent can run per session: turn off any other (`systemctl --user disable --now hyprpolkitagent`, for example). Then add a user unit, `~/.config/systemd/user/sula-polkit.service`:

```ini
[Unit]
Description=sula password prompt (polkit authentication agent)
PartOf=graphical-session.target
After=graphical-session.target
ConditionEnvironment=WAYLAND_DISPLAY

[Service]
ExecStart=/usr/bin/qs --path %h/.config/quickshell/sula/polkit.qml
Slice=session.slice
TimeoutStopSec=5sec
Restart=on-failure

[Install]
WantedBy=graphical-session.target
```

```sh
systemctl --user enable --now sula-polkit
```

sula pairs Bluetooth devices from its menu, including phones and keyboards that need a code. That takes a small program of its own: [how to set it up](bluetooth.md).

## Battery charge limit

The battery menu offers it on laptops that support it, as long as you may write to the file it lives in. One way is a udev rule, such as `/etc/udev/rules.d/99-battery-threshold.rules`:

```
SUBSYSTEM=="power_supply", KERNEL=="BAT*", RUN+="/bin/chgrp battery_ctl /sys$devpath/charge_control_end_threshold", RUN+="/bin/chmod g+w /sys$devpath/charge_control_end_threshold"
```

with your user in a `battery_ctl` group.
