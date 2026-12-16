pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// The blur is Hyprland's, from the layer rules in its config. Turned off in the settings, or with
// nothing to show through, kyma adds a rule of its own that takes it from its layers only. The rule
// lives in the running Hyprland, never in a file, and is added again when the config is reloaded.
// Another one gives kyma's window (the settings) the glass of the bar: only the wallpaper shows
// through it, never the windows behind, and no opacity for every window is added to it.
// With the liquid glass, the dock and the switcher ask for blur themselves, only over a window (BackgroundEffect).
// No `order` in a rule for the menus: it also stacks them, under the catcher, which then takes their clicks.
Singleton {
    id: blur
    readonly property bool off: !Options.blur || Options.transparency <= 0
    readonly property bool dockGlass: Options.dockGlass
    readonly property bool liquid: Options.liquid   // the menus blur by themselves, and the dock is clear
    onLiquidChanged: ask()
    readonly property bool plates: dockGlass && !liquid   // a flat dock is blurred as the bar, with only the wallpaper
    function ask() { Qt.callLater(apply); }   // once for all that changes together: two commands at once may end in any order
    function apply() {
        Quickshell.execDetached(["hyprctl", "eval", `
            for _, old in ipairs({ "kyma_app_backdrop", "kyma_dock_clear", "kyma_dock_glass", "kyma_sharp", "kyma_dock" }) do if _G[old] then _G[old]:set_enabled(false) end end
            kyma_dock_own = kyma_dock_own or hl.layer_rule({ name = "kyma-dock-own", match = { namespace = "^kyma-dock-plate$" }, no_anim = true, blur_popups = true, ignore_alpha = 0.05 })
            kyma_dock_flat = kyma_dock_flat or hl.layer_rule({ name = "kyma-dock-flat", match = { namespace = "^kyma-dock-plate$" }, blur = true, ignore_alpha = 0.45, xray = true })
            kyma_dock_flat:set_enabled(${plates && !off})
            kyma_switcher = kyma_switcher or hl.layer_rule({ name = "kyma-switcher", match = { namespace = "^kyma-switcher$" }, no_anim = true })
            kyma_switcher_flat = kyma_switcher_flat or hl.layer_rule({ name = "kyma-switcher-flat", match = { namespace = "^kyma-switcher$" }, blur = true, ignore_alpha = 0.45, xray = true })
            kyma_switcher_flat:set_enabled(${!liquid && !off})
            kyma_liquid_glass = kyma_liquid_glass or hl.layer_rule({ name = "kyma-liquid-glass", match = { namespace = "^kyma-(bar|menu)$" }, blur = false })
            kyma_liquid_glass:set_enabled(${liquid})
            kyma_sharp_layers = kyma_sharp_layers or hl.layer_rule({ name = "kyma-sharp-layers", match = { namespace = "^kyma-(bar|menu|dock-plate)$" }, blur = false, blur_popups = false })
            kyma_sharp_layers:set_enabled(${off})
            kyma_sharp_window = kyma_sharp_window or hl.window_rule({ name = "kyma-sharp-window", match = { class = "^(org\\\\.quickshell)$" }, no_blur = true })
            kyma_sharp_window:set_enabled(${off})
            kyma_window = kyma_window or hl.window_rule({ name = "kyma-window", match = { class = "^(org\\\\.quickshell)$" }, opacity = "1.0 override 1.0 override", xray = true })`]);
    }
    onOffChanged: ask()
    onDockGlassChanged: ask()
    Component.onCompleted: apply()   // also clears what a run before this one left
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (event.name === "configreloaded") blur.apply(); }
    }
}
