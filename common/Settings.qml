pragma Singleton
import QtQuick
import Quickshell

// "menu" hangs from each bar (SettingsPanel); "window" is
// one window, shared across screens (SettingsWindow).
Singleton {
    readonly property bool windowed: Options.settings === "window"
    property bool open: false   // the window
    property int page: -1       // the one in sight, in either; -1 is the main menu, where they open
}
