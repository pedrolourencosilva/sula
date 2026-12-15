pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// The blur is Hyprland's, from the layer rules in its config. Turned off in the settings, or with
// nothing to show through, kyma adds a rule of its own that takes it from its layers only. The rule
// lives in the running Hyprland, never in a file, and is added again when the config is reloaded.
// Another one gives kyma's window (the settings) the glass of the bar: only the wallpaper shows
// through it, never the windows behind, and no opacity for every window is added to it.
Singleton {
    id: blur
    readonly property bool off: !Options.blur || Options.transparency <= 0
    function apply() {
        Quickshell.execDetached(["hyprctl", "eval", `
            kyma_sharp = kyma_sharp or hl.layer_rule({ name = "kyma-sharp", match = { namespace = "^kyma-(bar|menu|dock|dock-bare)$" }, blur = false, blur_popups = false })
            kyma_sharp:set_enabled(${off})
            kyma_sharp_window = kyma_sharp_window or hl.window_rule({ name = "kyma-sharp-window", match = { class = "^(org\\\\.quickshell)$" }, no_blur = true })
            kyma_sharp_window:set_enabled(${off})
            kyma_window = kyma_window or hl.window_rule({ name = "kyma-window", match = { class = "^(org\\\\.quickshell)$" }, opacity = "1.0 override 1.0 override", xray = true })`]);
    }
    onOffChanged: apply()
    Component.onCompleted: apply()   // also clears what a run before this one left
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (event.name === "configreloaded") blur.apply(); }
    }
}
