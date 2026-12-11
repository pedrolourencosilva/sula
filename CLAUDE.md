# kyma

Pedro's own desktop shell for Hyprland, in Quickshell (QML). So far it is only a
status bar, shown on every monitor.

Everything in the repo is in English: file names, identifiers, comments, UI text,
commits. Talk to Pedro in European Portuguese.

Claude writes all the code; Pedro decides how it should look and behave, and tests it.

## Goal

A desktop that feels premium, with an identity of its own. macOS is a reference for
the *feel*, not a template for the *shape*.

- Keep (this is what makes it feel premium): few colours and font weights, consistent
  spacing, subtle glass and shadows, spring-like motion.
- Do not default to the macOS answer for layout, placement, shape or behaviour.
  Single elements may be borrowed when Pedro picks them, but the whole should not
  look like a Mac. When showing design options, include some that are not from macOS.

Known problem (2026-12-10): the current bar is close to a copy of the macOS menu bar
(full-width strip, bold app name on the left, SF Symbols, icons then clock on the
right). Pedro noticed and does not want the project to keep going that way. Do not
treat the bar's current form as settled, and do not change it without asking him.

Long term, kyma may replace [Serpantinum](https://github.com/ilyamiro/serpantinum)
piece by piece: own code for what is visible (bar, menus, dock, launcher), ready-made
programs behind it (see the next section). Not a rewrite of everything.

Serpantinum will be uninstalled when kyma is done, so nothing new may depend on it: no
`serpantinum` commands, no scripts of its own. Use system programs or Quickshell services.

## What is QML and what is not

What Pedro sees every day is QML, so it shares one design. What is critical or works
in the background uses existing programs, so a kyma crash cannot take it down.

| Piece | With |
|---|---|
| Bar and its menus, volume/brightness popup, launcher, dock, notifications, wallpaper picker | QML, in kyma |
| Drawing the wallpaper | awww or hyprpaper (undecided) |
| Lock screen | hyprlock |
| Password prompts | hyprpolkitagent |
| Colours | matugen |
| Clipboard history | cliphist (its list may be QML) |

This is the direction, not a task list: only the bar exists, and Serpantinum still does
the rest. Load each piece only when it opens, so the shell does not grow heavy.

## Performance

Very important to Pedro: he accepts slower development in exchange for better
performance. When two approaches differ in cost, prefer the lighter one even if it
takes longer to build, and say so when a visual effect has a real cost.

- Idle should cost next to nothing: react to events instead of polling, stop timers
  and animations when nothing is visible, and load menus only when they open.
- The GPU is the bottleneck (integrated, three monitors). Blur and large animated
  areas are the expensive part: measured 97 % GPU and 91 °C while switching wallpapers.
- Measure before and after (CPU, GPU, memory) instead of assuming, and report the numbers.

## Design rules

- One text colour at three intensities (text, dimmed, disabled), two weights
  (500, 600). Red only for alerts. No accent colour on the bar.
- All visual values live in `common/Theme.qml`; do not hard-code new ones elsewhere.
- **Motion follows Apple's philosophy. This matters a lot to Pedro; check it in every change.**
  - Everything that moves uses a spring (`common/Spring.qml`, about 0.4 s, almost no
    bounce), never a fixed-duration curve. One set of spring values, in `Theme`.
  - Motion can be interrupted: reversing halfway continues from the current position and
    speed, with no jump and no waiting for the animation to end.
  - Things come out of what was clicked and go back into it.
  - Parts that belong together move together; nothing pops in or out.
  - Motion explains a change, it is not decoration. Nothing runs while idle.
- A bar menu has the same tone as the bar where they meet, and darkens very gradually.
  Both blur only the wallpaper (`xray`), so a window behind does not break that.
- Tooltips are dark glass: `Theme.panel`, 1 px `Theme.outline`, with the blur drawn by Hyprland.
- Menu lines have an icon; the lists they unfold do not, and line up under the text
  (`Theme.menuIndent`). The tray keeps the icons of the apps.
- Icons are filled Material Symbols: SVG paths in `common/Icons.qml`, drawn by `Icon`.
  Exceptions, by Pedro's choice: RAM and battery are SF Symbols typed as characters
  (private-use code points); editors may show them as blanks, do not strip them.
- Tray icons are the apps' own, drawn in the bar's white by `common/MonoIcon.qml` and the
  shader `common/mono.frag`. It runs from the compiled `mono.frag.qsb`: rebuild it after an
  edit (command in the file), and keep both in git.
- Text uses `Label`, with `CurveRendering`. `NativeRendering` came out bolder than
  intended and `QtRendering` showed coloured fringes.

## Structure

- `shell.qml`: entry point, one `Bar` per screen. `~/.config/kyma/screens`, with one name per
  line, limits it to some
- `common/Menus.qml`: one menu open at a time, whatever the screen
- `common/`: `Theme` and `Icons` (singletons), `Label` and `Icon`
- `bar/BarItem.qml`: base for the text items: hover highlight, tooltip, click signals
- `bar/MenuHost.qml`: the bar's own menus. Glass that flows down from the bar under the
  clicked item; owns opening, closing and the spring. Nothing exists while closed
- `bar/SoundMenu.qml`, `bar/MediaMenu.qml`, `bar/CalendarMenu.qml`, `bar/NetworkMenu.qml`, `bar/BluetoothMenu.qml`,
  `bar/BatteryMenu.qml`, `bar/SystemMenu.qml`, `bar/ControlMenu.qml`, `bar/TrayMenu.qml`: the menus that use `MenuHost`. A menu with `wantsKeyboard` true gets the keyboard (Wi-Fi password)
- `bar/MenuRow.qml`, `bar/Switch.qml`, `bar/ContextMenu.qml`: pieces of those menus
- `bar/Tile.qml`, `bar/VolumeRow.qml`, `bar/BrightnessRow.qml`: pieces of the control centre.
  Never run its actions to test it; use a copy with `run()` only logging
- `common/Awake.qml`: whether the computer is kept awake; the inhibitor itself is in `Bar`
- `common/Vpn.qml`: the saved VPNs, through `nmcli`
- `common/BluetoothLink.qml`: connecting, pairing and searching. Searches only while the list
  shows and nothing is connecting. Quickshell 0.3.2 has no pairing agent, so whatever needs a
  code (phones, computers, keyboards) is left out of the list for now; Pedro wants all of them later
- `common/Lyrics.qml`, `bar/LyricsView.qml`: lyrics from lrclib.net (word by word when it
  has them), fetched only when the media menu is showing them
- `common/ChargeLimit.qml`: the battery's charge limit. Writes it to the firmware, where it has
  permission, and to `~/.config/kyma/charge-limit`; applies it again once per session. On Pedro's
  machine `~/Scripts/bateria/limite-80.sh` also does, at boot and on waking
- `common/Distro.qml`: the logo of the distribution, for the control centre. CachyOS's is in `Icons`
- Inside a `Loader`, `item` and `status` are the Loader's own properties, not ids from outside
- `common/Agenda.qml`, `common/ics.js`: calendar events, from the secret iCal addresses in
  `~/.config/kyma/calendars` (one per line; never print or commit them). Loaded when the
  calendar menu opens, at most every 15 minutes
- `common/Sensors.qml`: the one reading of memory and CPU temperature, for the bar (every 5 s)
  and the system menu (every 2 s while open); also finds the sensor and the graphics card
- `common/Processes.qml`: the user's processes joined by app, read from /proc by one shell that
  lives only while the Apps list is open. Never test Quit on real apps: use a copy that only logs
- `bar/Tray.qml`: left or right click on an icon opens its menu, middle click the app.
  `bar/TrayEntries.qml`: the entries; the app's separators become section gaps, and a
  submenu unfolds in place and scrolls when long
- `bar/Bar.qml`: which items exist and in what order

What the items do when clicked (left click unless said). None depends on Serpantinum:

| Item | Command |
|---|---|
| RAM, temperature | own menu, the same for both |
| Media | own menu; middle click play/pause |
| Network | own menu |
| Bluetooth | own menu; middle click turns it on or off |
| Sound | own menu; middle click mutes; right click does nothing; scroll changes the volume |
| Battery | own menu |
| Control centre (logo of the distribution) | own menu |
| Clock | own menu |

## Running and testing

`~/.config/quickshell/kyma` is a symlink to this folder. Hyprland starts it (`~/.config/hypr/config/autostart.lua`).

```sh
qs kill -c kyma
hyprctl eval 'hl.exec_cmd("qs -c kyma")'
grim -o DP-2 shot.png      # write it outside the repo
```

- Hot reload is not always triggered; restart before concluding that an edit did nothing.
- `qs` logs QML errors and `console.warn`; `playerctld` and portal warnings are harmless.
- A Qt version mismatch warning comes from the distro package, not from kyma.
- Baseline on 2026-12-10: 0.1 % CPU, about 160 MB.

## Environment facts

- Hyprland 0.57 is configured in Lua: `hyprctl keyword` and `hyprctl dispatch` do not
  work, use `hyprctl eval`. Reload with `hyprctl reload`, then check `hyprctl configerrors`.
- The blur rules for `kyma-bar` and `kyma-menu` (both with `blur_popups`) are in
  `~/.config/hypr/config/premium.lua`. A new layer needs its own rule. `xray` does not
  reach popups, so what needs it must be a layer.
- `DP-2` runs at 1.5 scale (2560x1440 logical, 3840x2160 in screenshots).
- Serpantinum still runs: dock (its bars are off, through its `bar.monitors` setting), wallpaper, notifications
  and lock screen. Do not edit its files (they are hard links); its settings are Pedro's.
