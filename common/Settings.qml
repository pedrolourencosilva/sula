pragma Singleton
import QtQuick
import Quickshell

// The settings, whatever shape they take (Options.settings): "side", a panel from each bar
// (SettingsPanel), or "window", one window for all the screens (SettingsWindow).
Singleton {
    readonly property bool windowed: Options.settings === "window"
    property bool open: false   // the window
    property int page: -1       // the one in sight, in either; -1 is the main menu, where they open
}
