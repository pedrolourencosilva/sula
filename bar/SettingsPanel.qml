import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common

// The settings as a menu: glass that comes down from the middle of the bar, one piece with it, as
// large as the window. It closes as a menu does: a click outside, the mark, Escape, its cross or
// another menu. Nothing exists while closed.
Scope {
    id: host
    readonly property var panelHost: host   // inside the catcher, `host` is its own
    required property var window   // the bar
    required property Item opener  // sula's mark

    property bool open: false
    readonly property Item openItem: open ? opener : null   // as in MenuHost: the bars leave it open

    // On a screen too small for it, it gives way.
    readonly property int menuWidth: Math.min(Theme.settingsWindowWidth, window.width - 2 * Theme.menuRadius)
    readonly property int menuHeight: Math.min(Theme.settingsWindowHeight, window.screen.height - Theme.barHeight - Theme.shadowReach)

    // Where the glass meets the bar.
    readonly property bool joined: loader.item !== null
    readonly property real joinLeft: Math.round((window.width - menuWidth) / 2)
    readonly property real joinRight: joinLeft + menuWidth
    readonly property real joinCorner: loader.item?.corner ?? 0

    function toggle() {
        Cove.tap();
        if (open) { close(); return; }
        if (!Settings.open) Settings.select("appearance");
        if (Settings.windowed) Settings.open = !Settings.open;
        else show();
    }
    function show() {
        open = true;
        Menus.opened(host);
    }
    Connections {   // the other shape was chosen, in the settings themselves: they change at once
        target: Settings
        function onShowRequested(screenName) {
            if (host.window.screen?.name === screenName) host.show();
        }
        function onWindowedChanged() {
            if (Settings.windowed && host.open) { host.close(); Settings.open = true; }
            else if (!Settings.windowed && Settings.open && Hyprland.focusedMonitor === Hyprland.monitorFor(host.window.screen)) {
                Settings.open = false;
                host.show();
            }
        }
    }
    function close() { open = false; }

    Connections {   // the launcher and the wallpaper picker take the bar's place
        target: Launch
        function onOpenChanged() { if (Launch.open) host.close(); }
    }

    // The folder chooser is a window, which would open under the menu: it goes up for it, and comes
    // down again on the same page.
    property bool away: false
    // The same while the bar is edited: up into the bar, and down again at Done.
    Connections {
        target: Arrange
        function onScreenChanged() {
            if (Arrange.editing && host.open) { host.away = true; host.close(); }
            else if (!Arrange.editing && host.away) { host.away = false; host.show(); }
        }
    }
    Connections {
        target: FolderChooser
        function onBusyChanged() {
            if (FolderChooser.busy && host.open) { host.away = true; host.close(); }
            else if (!FolderChooser.busy && host.away) { host.away = false; host.show(); }
        }
    }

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
            readonly property real bottom: Math.max(0, reveal.value * host.menuHeight)
            readonly property real corner: Math.min(Theme.menuRadius, bottom / 2)

            visible: true
            color: "transparent"
            screen: host.window.screen
            anchors { top: true; left: true; right: true }
            implicitHeight: host.menuHeight + Theme.shadowReach + Theme.shadowDrop
            exclusionMode: ExclusionMode.Normal   // starts where the bar ends
            exclusiveZone: 0
            WlrLayershell.namespace: "sula-menu"   // to share its blur rule
            WlrLayershell.keyboardFocus: host.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region { item: host.open ? area : null }

            Shortcut { sequence: "Escape"; onActivated: if (!pages.dismiss()) host.close() }
            ClickGuard {}

            MenuGlass {
                keepsPicture: true
                diffuseBevel: true
                anchors.fill: parent
                screen: panel.screen
                l: host.joinLeft
                r: host.joinRight
                b: panel.bottom
                c: panel.corner
                fade: Math.min(b, Theme.menuMaxHeight / 2)   // as dense as a menu where the text is
            }
            Item {
                id: area
                x: host.joinLeft
                width: host.menuWidth
                height: panel.bottom
                clip: true

                SettingsPages {
                    id: pages
                    // Present the glass before building the page's render layers.
                    // Keep the controls loaded so search can take focus immediately.
                    property bool presented: false
                    Connections {
                        target: area.Window.window
                        enabled: !pages.presented
                        function onFrameSwapped() { pages.presented = true; }
                    }
                    visible: presented
                    opacity: Math.max(0, Math.min(1, panel.bottom / Math.max(1, height)))
                    y: panel.bottom - height   // they come with the edge
                    width: parent.width
                    height: host.menuHeight
                    onClosed: host.close()
                }
            }
        }
    }
}
