# Bar and menus

The bar shows your workspaces, the current app, music, the clock and the state of the system. Click an item to open its menu.

![The control centre, open from the bar](../assets/readme/control-centre.webp)

## What each item does

| Item | Click | Middle click | Scroll |
|---|---|---|---|
| Sula's mark | Settings | | |
| Search | [Launcher](launcher.md) | | |
| Media | Player and lyrics | Play or pause | |
| Clock | Calendar | | |
| Memory, temperature | System | | |
| Keyboard layout | Layouts | | |
| Network | Networks | | |
| Bluetooth | Devices | Turn on or off | |
| Sound | Volume and devices | Mute | Change the volume |
| Battery | Battery and power mode | | |
| Notifications | Notifications | | |
| Control centre | Quick controls, lock, sleep and power | | |
| Tray icon | The app's menu | Open the app | |

Some items only show when they have something to say: Media while something plays, and Keyboard layout when you have more than one.

A symbol shows while an app uses the microphone or the camera, or shares the screen. Click it to see which. To notice apps that open the camera directly, as many do, it needs inotify-tools.

## Arrange it

Right click the bar and choose **Edit bar & widgets** to add, remove and move items. Right click an item to remove it.

The bar can be on any side of the screen, but not on the same side as the [dock](dock.md): **Settings → Bar & Dock**.

## Sula's mark

To have your distribution's logo in its place, right click it and turn on **Distro logo**. The switch is only there when the logo is installed.

## Workspaces

Each bar shows the workspaces open on its own monitor. Right click them for more:

- **All displays:** every monitor's, the same on every bar, with the one in use highlighted. Only with more than one monitor.
- **Numbers:** numbers in place of the dots, and the first letter of the named ones.
- **Empty workspaces:** the ones not open too. They are those your Hyprland rules give the monitor, or from 1 on. The number beside the switch says how many, from 1 to 10.

At most ten show at once. A tiny dot at an end means there are more.

## Choose the monitors

The bar is on every monitor. To have it only on some, put their names in `~/.config/sula/screens`, one per line:

```
DP-1
HDMI-A-1
```
