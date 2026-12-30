pragma Singleton
import QtQuick
import Quickshell
import qs.common.options

// The blur is Hyprland's, from the layer rules in its config. Turned off in the settings, or with
// nothing to show through, sula adds a rule of its own that takes it from its layers only. The rule
// lives in the running Hyprland, never in a file, and is added again when the config is reloaded.
// Another one gives sula's window (the settings) the glass of the bar: only the wallpaper shows
// through it, never the windows behind, and no opacity for every window is added to it.
// With the liquid glass, the dock and the switcher ask for blur themselves, only over a window (BackgroundEffect).
// The widgets move by themselves: Hyprland's own move, under the desktop being edited, had it blur the wallpaper again on every
// frame, for half a second after each drop (measured: 40 to 110 ms of GPU in every 140).
// The menus move by themselves too. The layer under a menu that takes the clicks outside it is as large as the screen and shows nothing: Hyprland's fade of it
// drew the whole screen again on every frame while the menu came, half of all that opening one cost (measured).
// A layer with nothing to blur has no `xray` either: one layer with it, on any screen, and Hyprland blurs the wallpaper of every
// screen again at each change of it, with nobody to show it (measured: 3.1 to 1.4 ms a frame on an empty 1080p screen).
// The password prompt has no shaders (polkit.qml): flat, it asks for the blur of what is behind it, with every material.
// The bar changes size when it goes to another side: Hyprland's stretch of that is off while it does.
// No `order` in a rule for the menus: it also stacks them, under the catcher, which then takes their clicks.
Singleton {
    readonly property bool off: !Options.blur || Options.transparency <= 0
    readonly property bool dockGlass: Options.dockGlass
    readonly property bool floatingBar: Place.plate <= 0   // once its glass has gone
    readonly property bool liquid: Options.liquid   // the menus blur by themselves, and the dock is clear
    readonly property bool plates: dockGlass && !liquid   // a flat dock is blurred as the bar, with only the wallpaper
    readonly property bool turning: Place.turning
    readonly property string script: `
            for _, old in ipairs({ "sula_app_backdrop", "sula_dock_clear", "sula_dock_glass", "sula_sharp", "sula_dock", "sula_floating_bar", "sula_sharp_layers", "sula_liquid_glass" }) do if _G[old] then _G[old]:set_enabled(false) end end
            sula_dock_own = sula_dock_own or hl.layer_rule({ name = "sula-dock-own", match = { namespace = "^sula-dock-plate$" }, no_anim = true, blur_popups = true, ignore_alpha = 0.05 })
            sula_dock_flat = sula_dock_flat or hl.layer_rule({ name = "sula-dock-flat", match = { namespace = "^sula-dock-plate$" }, blur = true, ignore_alpha = 0.45, xray = true })
            sula_dock_flat:set_enabled(${plates && !off})
            sula_widget = sula_widget or hl.layer_rule({ name = "sula-widget", match = { namespace = "^sula-widget$" }, no_anim = true })
            sula_widget_hand = sula_widget_hand or hl.layer_rule({ name = "sula-widget-hand", match = { namespace = "^sula-widget-hand$" }, no_anim = true })
            sula_still = sula_still or hl.layer_rule({ name = "sula-still", match = { namespace = "^sula-(menu|catcher|shade|ghost|color-picker)$" }, no_anim = true })
            sula_shots = sula_shots or hl.layer_rule({ name = "sula-shots", match = { namespace = "^sula-shot(-[a-z]+)?$" }, no_anim = true })
            sula_switcher = sula_switcher or hl.layer_rule({ name = "sula-switcher", match = { namespace = "^sula-switcher$" }, no_anim = true })
            sula_switcher_flat = sula_switcher_flat or hl.layer_rule({ name = "sula-switcher-flat", match = { namespace = "^sula-switcher$" }, blur = true, ignore_alpha = 0.45, xray = true })
            sula_switcher_flat:set_enabled(${!liquid && !off})
            sula_liquid_clear = sula_liquid_clear or hl.layer_rule({ name = "sula-liquid-clear", match = { namespace = "^sula-(bar|menu)$" }, blur = false, xray = false })
            sula_liquid_clear:set_enabled(${liquid})
            sula_bar_floats = sula_bar_floats or hl.layer_rule({ name = "sula-bar-floats", match = { namespace = "^sula-bar$" }, blur = false, blur_popups = false, xray = false })
            sula_bar_floats:set_enabled(${floatingBar})
            sula_prompt = sula_prompt or hl.layer_rule({ name = "sula-prompt", match = { namespace = "^sula-prompt$" }, no_anim = true })
            sula_prompt_blur = sula_prompt_blur or hl.layer_rule({ name = "sula-prompt-blur", match = { namespace = "^sula-prompt$" }, blur = true, ignore_alpha = 0.35 })
            sula_prompt_blur:set_enabled(${!off})
            sula_bar_turns = sula_bar_turns or hl.layer_rule({ name = "sula-bar-turns", match = { namespace = "^sula-bar$" }, no_anim = true })
            sula_bar_turns:set_enabled(${turning})
            sula_no_blur = sula_no_blur or hl.layer_rule({ name = "sula-no-blur", match = { namespace = "^sula-(bar|menu|dock-plate)$" }, blur = false, blur_popups = false, xray = false })
            sula_no_blur:set_enabled(${off})
            sula_sharp_window = sula_sharp_window or hl.window_rule({ name = "sula-sharp-window", match = { class = "^(org\\\\.quickshell)$" }, no_blur = true })
            sula_sharp_window:set_enabled(${off})
            sula_window = sula_window or hl.window_rule({ name = "sula-window", match = { class = "^(org\\\\.quickshell)$" }, opacity = "1.0 override 1.0 override", xray = true })`
}
