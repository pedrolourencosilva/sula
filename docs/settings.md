# Settings

Open them with `Super + I`, or click Sula's mark on the bar. They can open as a menu or as a window: **General → Open settings as**.

![The Appearance page of the settings](../assets/readme/settings.webp)

## Pages

| Page | What it has |
|---|---|
| **General** | Startup apps, calendars, clipboard, screenshots |
| **Accessibility** | Text size, pointer, visual effects |
| **Appearance** | Material, app theme, wallpaper |
| **Bar & Dock** | Where they are, their style, the window switcher |
| **Notifications** | Popups, Do Not Disturb, each app |
| **Displays** | Resolution, scale, arrangement, night light |
| **Sound** | Devices, sound effects |
| **Keyboard & mouse** | Layouts, shortcuts, mouse, touchpad |
| **Power & lock** | Battery, power mode, when to lock and sleep |
| **About** | Versions, updates, usage statistics, reporting a problem |

The [launcher](launcher.md) finds settings too: type part of the name, or start with `>`.

## Files

What you choose is kept in `~/.config/sula/`. You can edit these by hand:

| File | What it keeps |
|---|---|
| `options.json` | Most of the settings |
| `bar-layout.json` | What is on the bar, and where |
| `module-options.json` | What each part of the bar shows |
| `media.json` | What the music on the bar shows |
| `widgets.json` | The widgets of each monitor |
| `wallpaper.json` | [Wallpaper](wallpaper.md) options |
| `weather.json` | The city of the weather |
| `dock` | The pinned apps, one desktop id per line |
| `screens` | The monitors with a bar, one name per line |

## New versions

**About** > **New versions** says what Sula does when there is one:

- **Do nothing**: you only see it in the settings.
- **Notify me**: a notification, once for each version. This is the default.
- **Install automatically**: installed after five minutes without anyone at the computer, not during a video or a game. Sula restarts and tells you that it was updated. What needs your password waits for you in **About**.

## Update channel

A version is a tag, such as `v0.1`. To get each change as it is made, add this to `options.json`:

```json
{ "updateChannel": "main" }
```
