import QtQuick
import Quickshell
import qs.common

// The settings in a window of their own: it can be moved, stays while other apps are used and is in
// the dock and the switcher. Its normal size is fixed, and that makes Hyprland float it, in the middle,
// with no rule in its config. Hyprland rounds it and draws its border and shadow.
LazyLoader {
    active: Settings.open

    FloatingWindow {
        id: window
        title: AppNames.settingsName
        color: "transparent"
        minimumSize: Qt.size(Theme.settingsWindowWidth, Theme.settingsWindowHeight)
        maximumSize: minimumSize
        implicitWidth: Theme.settingsWindowWidth
        implicitHeight: Theme.settingsWindowHeight
        onClosed: Settings.open = false   // closed by Hyprland or from the dock

        Shortcut { sequence: "Escape"; onActivated: Settings.open = false }
        ClickGuard {}
        Rectangle {
            anchors.fill: parent
            color: BarTone.window
            // Dragged by any part of it with nothing to click, with no key held: what is clicked
            // lies over this and keeps its press.
            DragHandler {
                target: null
                grabPermissions: PointerHandler.TakeOverForbidden
                onActiveChanged: if (active) window.startSystemMove()
            }
        }
        SettingsPages {
            readonly property real fit: Math.min(Math.max(1, parent.width) / Theme.settingsWindowWidth,
                Math.max(1, parent.height) / Theme.settingsWindowHeight)
            transformOrigin: Item.TopLeft
            scale: fit
            width: parent.width / fit
            height: parent.height / fit
            named: true
            onClosed: Settings.open = false
        }
    }
}
