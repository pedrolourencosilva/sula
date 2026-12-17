pragma Singleton
import QtQuick
import Quickshell

// "menu" uses SettingsPanel until the menu is implemented. "window" uses
// SettingsWindow, shared across screens.
Singleton {
    readonly property bool windowed: Options.settings === "window"
    property bool open: false   // the window
    property int page: -1       // the one in sight, in either; -1 is the main menu, where they open
}
