# Using Sula

What each part does, its shortcuts, and the files behind it. To install it, see the [README](../README.md); to set it up by hand, [Setting up by hand](setup.md).

The shortcuts are for Hyprland's Lua config. The keys are suggestions: any will do.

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

## Window switcher

An icon per window, most recent first, in the middle of the focused screen; the chosen one grows. Hold Super and press Tab to move; letting go of Super goes to the chosen window (Enter or a click do too, Escape closes).

```lua
hl.bind("SUPER + Tab", hl.dsp.global("sula:switcher"))
hl.bind("SUPER + SHIFT + Tab", hl.dsp.global("sula:switcher-back"))
```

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

## Sounds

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

## Notifications

Only one program can show them: the first to start. Do not run another notification daemon (mako, dunst and so on) alongside sula.

## Screens

The bar shows up on every monitor. To limit it to some, put their names in `~/.config/sula/screens`, one per line.
