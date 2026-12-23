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

    function select(destination, setting = "") {
        anchor = "";
        page = destination;
        anchor = setting;
    }
}
