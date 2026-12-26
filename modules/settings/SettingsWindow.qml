import QtQuick
import Quickshell
import qs.common
import qs.services
import qs.common.state

// The settings in a window of their own: it can be moved, stays while other apps are used and is in
// the dock and the switcher. Its normal size is fixed, and that makes Hyprland float it, in the middle,
// with no rule in its config. Hyprland rounds it and draws its border and shadow.
LazyLoader {
    active: Settings.open

    Scope {
        FloatingWindow {
            id: window
            title: AppNames.settingsName
            color: "transparent"
            minimumSize: Qt.size(Theme.settingsWindowWidth, Theme.settingsWindowHeight)
            maximumSize: minimumSize
            implicitWidth: Theme.settingsWindowWidth
            implicitHeight: Theme.settingsWindowHeight
            onClosed: Settings.open = false   // closed by Hyprland or from the dock

            Shortcut { sequence: "Escape"; onActivated: if (Arrange.editing) Arrange.back(); else if (!pages.dismiss()) Settings.open = false }   // it is there until Edit has come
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
                id: pages
                readonly property real area: window.fullscreen ? 0.85 : 1
                readonly property real fit: area * Math.min(Math.max(1, parent.width) / Theme.settingsWindowWidth,
                    Math.max(1, parent.height) / Theme.settingsWindowHeight)
                // On a whole pixel of the display, or what is drawn as a picture comes out soft
                function onPixel(v) { return Math.round(v * outputScale) / outputScale; }
                x: onPixel((parent.width - width * fit) / 2)
                y: onPixel((parent.height - height * fit) / 2)
                transformOrigin: Item.TopLeft
                scale: fit
                onFitChanged: Settings.zoom = fit
                width: area * parent.width / fit
                height: area * parent.height / fit
                onClosed: Settings.open = false
            }
        }
        SettingsGenie { window: window }
    }
}
