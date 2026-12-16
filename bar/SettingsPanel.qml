import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common

// The settings: glass that flows down from the bar, under kyma's mark, to the bottom of the
// screen. It closes as a menu does: a click outside, the mark, Escape or another menu. Nothing exists
// while closed.
Scope {
    id: host
    readonly property var panelHost: host   // inside the catcher, `host` is its own
    required property var window   // the bar
    required property Item opener  // kyma's mark

    property bool open: false
    readonly property Item openItem: open ? opener : null   // as in MenuHost: the bars leave it open

    // Where the glass meets the bar. Its left edge is just outside the screen.
    readonly property bool joined: loader.item !== null
    readonly property real joinLeft: -2
    readonly property real joinRight: Theme.settingsWidth
    readonly property real joinCorner: loader.item?.corner ?? 0

    function toggle() {
        Cove.tap();
        if (open) { close(); return; }
        if (!Settings.open) Settings.page = -1;
        if (Settings.windowed) Settings.open = !Settings.open;
        else show();
    }
    function show() {
        open = true;
        Menus.opened(host);
    }
    Connections {   // the other shape was chosen, in the settings themselves: they change at once
        target: Settings
        function onWindowedChanged() {
            if (Settings.windowed && host.open) { host.close(); Settings.open = true; }
            else if (!Settings.windowed && Settings.open && Hyprland.focusedMonitor === Hyprland.monitorFor(host.window.screen)) {
                Settings.open = false;
                host.show();
            }
        }
    }
    function close() { open = false; }

    Spring { id: reveal; target: host.open ? 1 : 0 }

    LazyLoader {
        id: catcher
        active: host.open || reveal.value > 0
        MenuCatcher { host: panelHost }
    }

    LazyLoader {
        id: loader
        active: catcher.active

        PanelWindow {
            id: panel
            readonly property real bottom: Math.max(0, reveal.value * (height + Theme.menuRadius))   // the round corners end outside
            readonly property real corner: Math.min(Theme.menuRadius, bottom / 2)

            visible: true
            color: "transparent"
            screen: host.window.screen
            anchors { top: true; bottom: true; left: true }
            implicitWidth: Theme.settingsWidth + Theme.shadowReach + Theme.shadowDrop
            exclusionMode: ExclusionMode.Normal   // starts where the bar ends
            exclusiveZone: 0
            WlrLayershell.namespace: "kyma-menu"   // to share its blur rule
            WlrLayershell.keyboardFocus: host.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region { item: host.open ? area : null }

            Shortcut { sequence: "Escape"; onActivated: host.close() }
            ClickGuard {}

            MenuGlass {
                anchors.fill: parent
                screen: panel.screen
                l: host.joinLeft
                r: Theme.settingsWidth
                b: panel.bottom
                c: panel.corner
                fade: Math.min(b, Theme.menuMaxHeight / 2)   // as dense as a menu where the text is
            }
            Item {
                id: area
                property bool paper: true   // see Ink
                width: Theme.settingsWidth
                height: Math.min(panel.height, panel.bottom)
                clip: true

                SettingsPages {
                    width: parent.width
                    height: panel.height
                    opacity: Math.max(0, Math.min(1, reveal.value * 1.6 - 0.6))
                }
            }
        }
    }
}
