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

## Workspaces

Each bar shows the workspaces on its own monitor. With more than one monitor, right click them and turn on **All displays** to see every monitor's, in order. The one another monitor shows is dimmer.

## Choose the monitors

The bar is on every monitor. To have it only on some, put their names in `~/.config/sula/screens`, one per line:

```
DP-1
HDMI-A-1
```
