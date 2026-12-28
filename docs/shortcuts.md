# Shortcuts

Sula sets these the first time you use it, except those that your Hyprland config already uses.

| Shortcut | What it opens |
|---|---|
| `Super + Space` | [Launcher](launcher.md) |
| `Super + V` | [Clipboard history](clipboard.md) |
| `Super + .` | Emoji |
| `Print` | [Screenshot](screenshots.md) |
| `Super + Shift + C` | [Colour picker](screenshots.md#colour-picker) |
| `Alt + Tab` | [Window switcher](dock.md#window-switcher) |
| `Alt + Shift + Tab` | Window switcher, back |
| `Super + A` | [Control centre](bar.md) |
| `Super + N` | Notifications |
| `Super + M` | Media, while something plays |
| `Super + I` | [Settings](settings.md) |
| `Super + Shift + W` | [Wallpapers](wallpaper.md) |
| `Super + L` | [Lock screen](lock-screen.md) |

If `Super + V` or `Super + M` is taken, Sula tries it with `Shift`. Calendar, Network, Edit bar & widgets and Sleep have no shortcut until you give them one.

The shortcut of a menu also closes it.

## Change a shortcut

To see them all, open the launcher and search for **Show keyboard shortcuts**.

Go to **Settings → Keyboard & mouse → Keyboard shortcuts**, select a shortcut and press the new keys. Backspace leaves it with none, and × brings back the default.

## In Hyprland's config

You can also set them in `~/.config/hypr/hyprland.lua`. Any keys will do:

```lua
hl.bind("SUPER + X", hl.dsp.global("sula:launcher"))
```

| Name | What it opens |
|---|---|
| `sula:launcher` | Launcher |
| `sula:clipboard` | Clipboard history |
| `sula:emoji` | Emoji |
| `sula:screenshot` | Screenshot |
| `sula:color-picker` | Colour picker |
| `sula:switcher`, `sula:switcher-back` | Window switcher, forwards and backwards |
| `sula:control` | Control centre |
| `sula:notices` | Notifications |
| `sula:calendar` | Calendar |
| `sula:media` | Media |
| `sula:network` | Network |
| `sula:settings` | Settings |
| `sula:edit` | Edit bar & widgets |
| `sula:wallpapers` | Wallpapers |
| `sula:lock` | Lock screen |
| `sula:sleep` | Sleep |

## Volume and brightness keys

Hyprland changes the level and tells Sula to show it, so the keys work without Sula too. The brightness keys need brightnessctl.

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
