import QtQuick
import Quickshell
import qs.common

// The settings in a window of their own: it can be moved, stays while other apps are used and is in
// the dock and the switcher. Its size is fixed, and that makes Hyprland float it, in the middle,
// with no rule in its config. Hyprland rounds it and draws its border and shadow.
LazyLoader {
    active: Settings.open

    FloatingWindow {
        title: "Settings"
        color: "transparent"
        minimumSize: Qt.size(Theme.settingsWindowWidth, Theme.settingsWindowHeight)
        maximumSize: minimumSize
        implicitWidth: Theme.settingsWindowWidth
        implicitHeight: Theme.settingsWindowHeight
        onClosed: Settings.open = false   // closed by Hyprland or from the dock

        Shortcut { sequence: "Escape"; onActivated: Settings.open = false }
        ClickGuard {}
        Rectangle { anchors.fill: parent; color: BarTone.window }
        SettingsPages {
            anchors.fill: parent
            named: true
            onClosed: Settings.open = false
        }
    }
}
