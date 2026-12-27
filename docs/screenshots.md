# Screenshots and colour picker

Press `Print` and drag over what you want. The screen freezes first, so open menus stay in the picture.

It needs grim and wl-clipboard. The editor also needs Python 3.

## Take a screenshot

The shot is copied and shrinks to a corner, where it stays a few seconds.

| Do this | To |
|---|---|
| Point at it | Edit it, or open, copy, show in the folder or delete it |
| Drag it into an app | Share it |
| Push it off the screen | Put it away |

Hold `Shift` as you let go of the selection to go straight to the editor.

Shots are saved to the folder in **Settings → General → Screenshots**. With **Save screenshots** off, they are only copied.

## Edit it

Crop, draw arrows, boxes, lines and text, or blur what should not be read. `Enter` keeps the changes and copies the result. `Esc` leaves the shot as it was.

## From a script

`scripts/screenshot` takes one from Hyprland's config or a terminal:

| Command | What it takes |
|---|---|
| `scripts/screenshot screen` | The focused screen |
| `scripts/screenshot region` | A region, also when Sula is not running (needs slurp and jq, and hyprpicker to freeze) |

```lua
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("~/.config/quickshell/sula/scripts/screenshot screen"))
```

## Colour picker

Press `Super + Shift + C` and click to copy the colour of a pixel as HEX.

| Do this | To |
|---|---|
| Scroll, or `+` and `-` | Magnify more or less, up to 16×. All the way down hides the lens |
| Click | Copy the colour |
| `Esc` or right click | Cancel |

It needs grim, Python 3, wl-clipboard and `notify-send`.

## Keep the pointer on one monitor

An optional module keeps the pointer on the monitor until you finish the selection. It also makes **Edit bar & widgets** smoother over see-through windows.

```sh
cmake -S native -B native/build -DCMAKE_BUILD_TYPE=Release
cmake --build native/build
```

It needs a C/C++ toolchain, CMake, pkg-config, Qt 6.10 or later (Gui private headers, Qml and WaylandClient), Wayland client headers, wayland-scanner and wayland-protocols. Build it again when Qt updates.
