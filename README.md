# sula

A small, quiet desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org).

For now it is just a status bar (workspaces, current app, system stats, media, tray, network, sound, battery, control centre and clock), notifications, a launcher, a clipboard history, a dock, the wallpaper, and a popup for the volume, brightness and Caps Lock keys.

## Renaming kyma to sula

Keep your existing settings by moving `~/.config/kyma` to `~/.config/sula`
before starting the new version. Move the `kyma` folders under
`XDG_STATE_HOME` and `XDG_CACHE_HOME` the same way (defaults are
`~/.local/state` and `~/.cache`). Create the `quickshell/sula` link shown below
and update Hyprland's autostart, `sula:` shortcuts and `sula-*` layer rules.
If you use the password prompt, stop and disable the old `kyma-polkit` unit
before enabling `sula-polkit`. Rebuild the native module for the new QML import.

For SDDM, move `/var/lib/kyma` to `/var/lib/sula` to keep the wallpaper, fonts
and display scales. Install the updated `system/sddm/` theme under
`/usr/share/sddm/themes/sula` and update the SDDM configuration to
`Current=sula`. If an autostart entry under `~/.config/autostart` has the
`X-Kyma-Startup=true` marker, rename that key to `X-Sula-Startup` so sula can
continue to manage it.

## Install

On Arch Linux and its relatives, with Hyprland:

```sh
curl -fsSL https://raw.githubusercontent.com/pedrolourencosilva/sula/main/scripts/install | sh
```

Or step by step, which does the same:

```sh
git clone https://github.com/pedrolourencosilva/sula.git ~/.local/share/sula
~/.local/share/sula/scripts/sula install
```

It shows what it will do and asks before changing anything. `--dry-run` only shows it. On other distributions, set it up by hand, as
the next sections say. Then use:

| | |
|---|---|
| `sula check` | Check for problems |
| `sula update` | Update to the latest version |
| `sula rollback` | Go back to the previous version |
| `sula restart` | Restart Sula |
| `sula report` | Report a problem: shows the versions and the last crash, and opens the form on GitHub |
| `sula uninstall` | Uninstall Sula and restore the files it changed |

A version is a tag, such as `v0.1`. To get each change as it is made, put `"updateChannel": "main"` in `~/.config/sula/options.json`.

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

Cove is sula's original sound set in `assets/sounds/cove/`. `scripts/make-cove` draws it (needs numpy). It uses PipeWire's `pw-play`
for controls, writing in a field (passwords included), opening the launcher,
expanding the dock with the pointer, screenshots
copied to the clipboard, notifications, and passwords refused or accepted. Do Not Disturb silences
notification sounds, including critical notifications. The battery warning is separate:
it sounds once at 5% or below on battery, and resets on AC or above 6%.

Bluetooth and charger changes come from BlueZ and UPower. USB uses one
`udevadm monitor` listener and skips devices on an entirely hardwired port chain.
Ports of unknown type keep their sound. `scripts/start` plays the login cue
once per Hyprland session. Log out in the control centre plays the matching cue
before requesting logout. Set `SULA_SOUNDS=0` in the session environment to
disable Cove. The lock cues depend on hyprlock's log reaching
the user journal. The login screen runs separately and needs Qt Multimedia and
an audio output available to SDDM for its sounds.

## Widgets

Clocks, the calendar, the music, the system and the weather can sit on the desktop, behind the windows. There are none at first: right click
the desktop, or open Settings, Bar & Dock, and choose Edit bar & widgets. Drag one from the piles at the bottom. Let it go against
another to join them in one plate; pull it out to separate them, or drag the plate by the bar on its upper edge. A right click on a
widget changes its version and size, or removes it.

Each monitor has its own, kept in `~/.config/sula/widgets.json`; those of an unplugged one wait for it. The right click on the empty
desktop needs sula to draw the wallpaper, and a Hyprland bind on the same button takes its place.

### Weather

It is off at first, and nothing is asked of the network until it is in use. Add it to the bar, or as a widget, in Edit bar & widgets.
The forecast comes from [Open-Meteo](https://open-meteo.com/) (CC BY 4.0), free for non-commercial use. It is for the city of the
system's time zone, or for one chosen in the menu, kept in `~/.config/sula/weather.json`. Only coordinates rounded to about 11 km
are sent, and the names you search for.

## First use

On a new installation a card next to the notifications says where things are, with the shortcuts you have. It stays until you close it. To see it again, type "Get started" in the launcher.

## Settings

The bar and the dock can each be on any side of the screen, never the same one, and the dock can be turned off: Bar & Dock, in the settings.

A click on sula's mark, at the left of the bar, opens the settings. They can also have a key:

```lua
hl.bind("SUPER + I", hl.dsp.global("sula:settings"), { description = "Settings" })
```

Edit bar & widgets can have one too; the same key again ends it:

```lua
hl.bind("SUPER + SHIFT + E", hl.dsp.global("sula:edit"))
```

The choices are kept in `~/.config/sula/` (`options.json`, `media.json`, `wallpaper.json`, `widgets.json`), which can be edited by hand.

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

## Menus of the bar

Each opens from its item, on the bar of the focused screen, also with a shortcut:

```lua
hl.bind("SUPER + G", hl.dsp.global("sula:control"))    -- control centre
hl.bind("SUPER + N", hl.dsp.global("sula:network"))
hl.bind("SUPER + M", hl.dsp.global("sula:media"))      -- only while something plays
hl.bind("SUPER + K", hl.dsp.global("sula:calendar"))
hl.bind("SUPER + SHIFT + N", hl.dsp.global("sula:notices"))    -- notifications
```

The same key again closes it.

## Window switcher

An icon per window, most recent first, in the middle of the focused screen; the chosen one grows. Hold Super and press Tab to move; letting go of Super goes to the chosen window (Enter or a click do too, Escape closes).

```lua
hl.bind("SUPER + Tab", hl.dsp.global("sula:switcher"))
hl.bind("SUPER + SHIFT + Tab", hl.dsp.global("sula:switcher-back"))
```

## Launcher

Opens with a shortcut of Hyprland, in Lua:

```lua
hl.bind("SUPER + X", hl.dsp.global("sula:launcher"))
```

The magnifier in the bar opens it too, and so does Search in the right click menu of the bar and of the desktop. Without a prefix it finds the apps, what sula does (screenshots, the colour picker, the clipboard history, the menus of the bar) and the settings.

It opens apps, goes to their open windows, works out sums and converts units ("10 km", "10 km in miles"). Start with `>` for sula's settings, with `/` to search files (faster with `fd` installed), with `?` to search the web and with `:` for emoji and symbols. Enter on an open app goes to its last used window. The right arrow or Shift+Enter shows its windows and actions, and Tab completes its name.

The emoji can have a shortcut of their own. They need a colour emoji font, such as Noto Color Emoji. Enter copies, Shift+Enter also pastes, and a right click chooses the skin tone:

```lua
hl.bind("SUPER + PERIOD", hl.dsp.global("sula:emoji"))
```

## Clipboard history

Needs [cliphist](https://github.com/sentriz/cliphist) and wl-clipboard. sula records what you copy, so there is nothing else to start; it opens with another shortcut:

```lua
hl.bind("SUPER + H", hl.dsp.global("sula:clipboard"))
```

Enter copies, Shift+Enter also pastes, the right arrow (or the arrow of the row) shows the whole text or image, and Shift+Delete deletes. A right click offers to pin an entry or delete it. Clear all, at the bottom, deletes everything that is not pinned.

It keeps the last 200 entries in `~/.local/state/sula`. What a password manager marks as secret is left out, but not all of them mark it: browser extensions usually do not.

## Dock

A line of marks at the bottom of the screen, one per app: it grows into icons with the pointer there, or when no window covers it. It reserves no space.
On a new installation it stays open until you turn off Always show the Dock in Settings, Bar & Dock, and starts with Search, which opens the launcher. It stays first, in a section of its own. A right click takes Search out, and the settings bring it back.

Click an app to open it or go to its windows; middle click opens another window. A right click pins it, and dragging reorders. The pinned apps are in `~/.config/sula/dock`, one desktop id per line. With none, it shows the open apps.

## Wallpaper

sula draws it in a process of its own, so it stays if the shell is restarted. The picker opens with a shortcut:

```lua
hl.bind("SUPER + SHIFT + SPACE", hl.dsp.global("sula:wallpapers"))
```

Type to search, move with the arrows or the wheel, and press Enter or click to set it. It shows the images in `Pictures/Wallpapers`; another folder, and other options, go in `~/.config/sula/wallpaper.json`:

```json
{ "folder": "~/Images/Walls", "transition": "fade", "colors": true }
```

`transition` can also be `"none"`. With [matugen](https://github.com/InioX/matugen) installed and a `~/.config/matugen/config.toml` of your own, sula runs it after each change, so the programs you gave it templates for follow the wallpaper. Turn that off with `"colors": false`.

## Screenshots

The bar shows a symbol while an app uses the microphone, the camera or shares the screen. To see the apps that open a camera directly, as many do, it needs inotify-tools.

Print in sula (`sula:screenshot`) freezes the monitor under the pointer, so menus stay in the shot, and copies the region you drag. It needs grim and wl-clipboard. `scripts/screenshot` also copies a shot: `screen` for the focused screen, or `region` with slurp when sula is not running (needs slurp and jq; hyprpicker to freeze).

While sula runs, the shot then shrinks to a corner and stays there a few seconds: point at it to edit it or for more (open, copy, show in the folder, delete), drag it into an app, or push it off the screen. Shots are saved to a folder you choose in the settings, under General. With "Save screenshots" off they are only copied, and that menu offers to save the one on show.

The editor crops, draws arrows, boxes, lines and text, and blurs what should not be read. Let go of the selection with Shift held to go straight to it. Enter keeps the changes, in the place of the shot and in the clipboard; Escape leaves it as it was. It needs Python 3.

Build the optional Wayland module to keep the pointer inside that monitor until you finish or cancel, and to make Edit bar & widgets smoother over see-through windows. It needs a C/C++ toolchain, CMake, pkg-config, Qt 6.10 or later (Gui private headers, Qml and WaylandClient), Wayland client headers, wayland-scanner and wayland-protocols. Build it again when Qt updates. It is loaded only when one of them opens.

```sh
cmake -S native -B native/build -DCMAKE_BUILD_TYPE=Release
cmake --build native/build
```

```lua
hl.bind("Print", hl.dsp.global("sula:screenshot"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("~/.config/quickshell/sula/scripts/screenshot screen"))
```

### Colour picker

Super+P opens the Sula eyedropper. Scroll up to freeze the current screen and magnify the pixel under the tip up to 16×. Scroll back down to 1× to close the magnifier and resume the live view. Click to copy the pixel's HEX value and show a notification. Press Escape or right-click to cancel. The picker needs `grim`, Python 3, `wl-clipboard` and `notify-send`.

```lua
hl.bind("SUPER + P", hl.dsp.global("sula:color-picker"))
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

sula pairs Bluetooth devices from its menu, including phones and keyboards that need a code. That takes a small program of its own: [how to set it up](docs/bluetooth.md).

## Notifications

Only one program can show them: the first to start. Do not run another notification daemon (mako, dunst and so on) alongside sula.

## Layout

- `shell.qml`: entry point
- `modules/`: what is on the screen, a folder for each part: `bar/`, `menus/` (what opens from the bar), `launcher/`, `dock/` (and the window
  switcher), `notices/`, `screenshot/`, `widgets/`, `settings/` and `edit/` ("Edit bar & widgets")
- `common/`: the look: the theme, the spring, text and icons
- `common/options/`: what the user chose, and how it is saved and applied
- `common/state/`: what the shell is showing: the open menu, the launcher, the notifications
- `services/`: what the system tells and does: sound, screens, Bluetooth, weather
- `pieces/`: what the windows share: the glass, buttons, sliders
- `scripts/`: what runs outside the shell (screenshots)
- `system/`: what other programs use: `lock/` (the configs of hyprlock and hypridle), `sddm/` (the login screen), `apps/` (sula's colours in GTK, Qt and Zathura)
- `assets/`: what is not code: `sounds/`, `names/` (of emoji and units), `licenses/`
- `native/`: what is compiled: the Bluetooth program and a small plugin for the pointer

The bar shows up on every monitor. To limit it to some, put their names in `~/.config/sula/screens`, one per line.

## Battery charge limit

The battery menu offers it on laptops that support it, as long as you may write to the file it lives in. One way is a udev rule, such as `/etc/udev/rules.d/99-battery-threshold.rules`:

```
SUBSYSTEM=="power_supply", KERNEL=="BAT*", RUN+="/bin/chgrp battery_ctl /sys$devpath/charge_control_end_threshold", RUN+="/bin/chmod g+w /sys$devpath/charge_control_end_threshold"
```

with your user in a `battery_ctl` group.

## Privacy

Sula has no accounts. It goes online only for these, and each service sees your IP address:

| For | When | What is sent |
|---|---|---|
| Lyrics, from [LRCLIB](https://lrclib.net) | You open the media menu while something plays | Artist, title, album and length |
| Weather, from [Open-Meteo](https://open-meteo.com/en/terms) | Weather is in the bar or in a widget | Your city, or the city of your time zone, to about 11 km, and the names you search for |
| Updates, from GitHub | You open the settings or run `sula update`; every hour with update notifications on | Nothing about you |
| Calendars | You add a calendar by its link | The link, to the site it is on |
| Album covers | A player gives the address of a cover | The address, to the site it is on |
| Usage statistics, to Sula's server on Cloudflare | Once a week, only if you said yes | Versions of Sula, Hyprland and Quickshell, distribution, graphics brand, laptop or not, number of screens and of crashes |

Usage statistics have no ID, and your IP address is not stored. Answers are deleted within 30 days; only weekly totals are kept.
`sula telemetry show` shows what is sent, and `sula telemetry off` stops it. Questions: [open an issue](https://github.com/pedrolourencosilva/sula/issues).

Searching the web from the launcher opens your browser.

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
