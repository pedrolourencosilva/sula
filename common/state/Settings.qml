pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.common.options

// "menu" hangs from each bar (SettingsPanel); "window" is
// one window, shared across screens (SettingsWindow).
Singleton {
    id: settings
    readonly property bool windowed: Options.settings === "window"
    property bool open: false
    property string page: "appearance"
    property string anchor: ""
    // How much larger than its size the window draws them (full screen): what is kept as a picture has to be made that much larger
    property real zoom: 1
    onOpenChanged: if (!open) zoom = 1

    // The panel that was open last stays made, out of sight and with nothing running, for the next time (SettingsPanel). Only one.
    property var kept: null
    onWindowedChanged: if (windowed) kept = null

    // Opens them at what was found (an entry of SettingsIndex), on the focused screen. SettingsPages takes `asked`.
    property var asked: null
    signal summoned()
    function show(entry) {
        if (entry.open) { entry.open(); return; }   // it is not in the settings
        select(entry.page);
        asked = entry;
        if (windowed || Menus.bars.length === 0) open = true;   // with no bar, there is nothing for the menu to hang from
        summoned();
    }
    // Asked for on a screen with no bar, which would have opened them: in the window, whatever shape was chosen
    Connections {
        target: Menus
        function onAsked(name) {
            if (name !== "settings" || Menus.bars.some(bar => bar.screen?.name === Hyprland.focusedMonitor?.name)) return;
            if (!settings.open) settings.select("appearance");
            settings.open = !settings.open;
        }
    }

    function select(destination, setting = "") {
        anchor = "";
        page = destination;
        anchor = setting;
    }
}
