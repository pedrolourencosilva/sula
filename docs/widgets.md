# Widgets and weather

Clocks, the calendar, music, the system and the weather can sit on the desktop, behind the windows. There are none at first.

![Editing the bar and the widgets](../assets/readme/widgets.webp)

## Add and arrange

To add a widget, right click the desktop, or open **Settings → Bar & Dock**, and choose **Edit bar & widgets**. Then drag one from the piles at the bottom.

The rest works there and on the desktop itself:

| Do this | To |
|---|---|
| Drag a widget | Move it |
| Let it go over another | Join them |
| Drag joined widgets by the middle | Move them together |
| Drag one of them by its outer part | Separate it |
| Right click | Change the version or size, or remove it |

Each monitor has its own widgets, kept in `~/.config/sula/widgets.json`. Those of an unplugged monitor wait for it.

The right click on the desktop needs Sula to draw the [wallpaper](wallpaper.md). If Hyprland has a bind on the same button, that one is used instead.

## Weather

The weather is off until you add it to the bar or as a widget, in **Edit bar & widgets**. It shows the city of your time zone. To choose another, open its menu.

The forecast comes from [Open-Meteo](https://open-meteo.com/), free for non-commercial use. See [Privacy](privacy.md) for what is sent.
