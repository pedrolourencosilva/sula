pragma Singleton
import QtQuick
import Quickshell

// "menu" hangs from each bar (SettingsPanel); "window" is
// one window, shared across screens (SettingsWindow).
Singleton {
    readonly property bool windowed: Options.settings === "window"
    property bool open: false
    property string page: "appearance"
    property string anchor: ""

    // Opens them at what was found (an entry of SettingsIndex), on the focused screen. SettingsPages takes `asked`.
    property var asked: null
    signal summoned()
    function show(entry) {
        if (entry.open) { entry.open(); return; }   // it is not in the settings
        select(entry.page);
        asked = entry;
        if (windowed) open = true;
        summoned();
    }

    function select(destination, setting = "") {
        anchor = "";
        page = destination;
        anchor = setting;
    }
}
