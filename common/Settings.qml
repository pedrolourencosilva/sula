pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// "menu" hangs from each bar (SettingsPanel); "window" is
// one window, shared across screens (SettingsWindow).
Singleton {
    readonly property bool windowed: Options.settings === "window"
    property bool open: false
    property string page: "appearance"
    property string anchor: ""
    signal showRequested(string screenName)

    function select(destination, setting = "") {
        anchor = "";
        page = destination;
        anchor = setting;
    }

    function showPage(destination, setting = "", screenName = Hyprland.focusedMonitor?.name ?? "") {
        select(destination, setting);
        if (windowed) {
            Menus.host?.close();
            if (open) {
                const window = Dock.windows(AppNames.own).find(window => window.title === AppNames.settingsName);
                if (window) Dock.go(window);
            } else {
                open = true;
            }
        } else {
            showRequested(screenName || Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || "");
        }
    }
}
