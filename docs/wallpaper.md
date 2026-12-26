# Wallpaper

Choose a wallpaper with `Super + Shift + W`. Type to search, move with the arrows or the wheel, and press Enter or click to set it.

![Choosing a wallpaper](../assets/readme/wallpapers.webp)

It shows the images in `Pictures/Wallpapers`. You can choose another folder, and a wallpaper for each display, in **Settings → Appearance**.

Sula draws the wallpaper in a process of its own, so it stays if the shell restarts.

## Configuration

The options are in `~/.config/sula/wallpaper.json`:

```json
{ "folder": "~/Images/Walls", "transition": "fade", "colors": true }
```

| Key | What it does |
|---|---|
| `folder` | Where your images are |
| `transition` | `"fade"` between wallpapers, or `"none"` |
| `colors` | Run [matugen](https://github.com/InioX/matugen) after each change |

## Colours for other apps

With matugen installed and your own `~/.config/matugen/config.toml`, the programs you have templates for follow the wallpaper. To turn that off, set `"colors": false`.
