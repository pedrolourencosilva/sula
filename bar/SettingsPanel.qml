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
    readonly property int menuHeight: Math.min(Theme.settingsWindowHeight, window.screen.height - Theme.barHeight - Theme.shadowReach - Options.menuOffset)

    // Where the glass meets the bar.
    readonly property bool joined: reveal.value > 0
    readonly property real joinLeft: Math.round((window.width - menuWidth) / 2)
    readonly property real joinRight: joinLeft + menuWidth
    readonly property real joinCorner: loader.item?.corner ?? 0

    // Made as the button goes down and unseen until it is let go, as in MenuHost.
    property bool coming: false
    function prepare() {
        if (loader.item || Settings.windowed) return;
        if (!Settings.open) Settings.select("appearance");
        coming = true;
        Menus.coming = host;
    }
    function abandon() { coming = false; }
    function toggle() {
        Cove.tap();
        if (open) { close(); return; }
        if (!Settings.open) Settings.select("appearance");
        if (Settings.windowed) Settings.open = !Settings.open;
        else show();
    }
    function show() {
        open = true;
        Menus.abandon();   // after open, which keeps it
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
    Connections { target: Menus; function onLeft(screenName) { if (host.open && screenName === host.window.screen?.name) host.close(); } }

    Connections {   // the launcher and the wallpaper picker take the bar's place
        target: Launch
        function onOpenChanged() { if (Launch.open) host.close(); }
    }

    // The folder chooser is a window, which would open under the menu: it goes up for it, and comes
    // down again on the same page.
    property bool away: false
    // The same while the bar is edited: up into the bar, and down again at Done. Kept meanwhile, with the picture
    // its glass has from before the dark: made again, it waited for the dark to go and came with a stutter
    // (Pedro, 2026-12-22).
    property bool aside: false   // until it is back: the dark waits for it (EditShade)
    // It goes up once the desktop has covered the windows: with them still in sight, the first five frames, the fastest,
    // came at half the rate (measured 2026-12-23).
    property bool waiting: false
    Timer { id: late; interval: 150; onTriggered: host.leave() }
    function leave() { if (waiting) { waiting = false; close(); } }
    property bool dark: false    // some of the dark is still on this screen
    readonly property bool back: open && reveal.value > 0.99
    onBackChanged: if (back) aside = false
    onOpenChanged: if (!open && !Arrange.editing) aside = false
    Connections {
        target: Arrange
        function onScreenChanged() {
            if (Arrange.editing && host.open) {
                host.aside = true;
                host.waiting = true;
                if (Arrange.screen === host.window.screen.name) late.restart();
                else host.leave();
            } else if (!Arrange.editing && host.waiting) {   // it had not left
                host.waiting = false;
                host.aside = false;
            } else if (!Arrange.editing && host.aside) {
                if (!Launch.open && !(Menus.host !== host && Menus.host?.open)) host.show();   // nothing else was opened meanwhile
                else host.aside = false;
            }
        }
        function onVeiledChanged() { if (Arrange.veiled === host.window.screen?.name) host.leave(); }
    }
    Connections {
        target: FolderChooser
        function onBusyChanged() {
            if (FolderChooser.busy && host.open) { host.away = true; host.close(); }
            else if (!FolderChooser.busy && host.away) { host.away = false; host.show(); }
        }
    }

    Spring { id: reveal; target: host.open && (loader.item?.ready ?? false) ? 1 : 0 }

    LazyLoader {
        id: catcher
        active: host.open || host.coming || host.aside || reveal.value > 0
        MenuCatcher { host: panelHost }
    }

    LazyLoader {
        id: loader
        active: catcher.active

        PanelWindow {
            id: panel
            // Let Qt create the surface and its render layers before the edge starts moving.
            readonly property bool ready: start.ready
            readonly property real margin: Math.min(host.joinLeft, Theme.shadowReach + Theme.shadowDrop)
            readonly property real bottom: Math.max(0, reveal.value * host.menuHeight)
            readonly property real corner: Math.min(Theme.menuRadius, bottom / 2)
            readonly property bool moving: ready && reveal.value <= 0.98   // from just before: fewer frames lost

            visible: true
            color: "transparent"
            screen: host.window.screen
            anchors { top: true; left: true }
            margins.left: host.joinLeft - margin
            implicitWidth: host.menuWidth + 2 * margin
            readonly property bool detached: Options.detachedMenus
            implicitHeight: host.menuHeight + Theme.shadowReach + Theme.shadowDrop + glass.offset
            exclusionMode: ExclusionMode.Normal   // starts where the bar ends
            exclusiveZone: 0
            WlrLayershell.namespace: "sula-menu"   // to share its blur rule
            WlrLayershell.layer: host.aside || host.dark || Arrange.near === host.window.screen.name ? WlrLayer.Overlay : WlrLayer.Top   // over the dark of the editing
            // The keyboard only after the first frame: taken as the layer maps, Hyprland drew at half
            // the rate for the first quarter second of the reveal (measured 2026-12-21).
            WlrLayershell.keyboardFocus: host.open && ready ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region { item: host.open ? footprint : null }

            Shortcut { sequence: "Escape"; onActivated: if (!pages.dismiss()) host.close() }
            ClickGuard {}
            GlassReady { id: start; plate: glass; frames: 2 }   // large: with one, it lost a frame more

            MenuGlass {
                id: glass
                detached: panel.detached
                high: true
                keepsPicture: true
                diffuseBevel: true
                anchors.fill: parent
                screen: panel.screen
                across: host.joinLeft - panel.margin
                l: panel.margin
                r: l + host.menuWidth
                b: panel.bottom
                c: panel.corner
                fade: Math.min(b, Theme.menuMaxHeight / 2)   // as dense as a menu where the text is
            }
            // Keep the Wayland input region fixed during the reveal. Clicks in the
            // part the glass has not reached still close the menu.
            MouseArea {
                id: footprint
                y: glass.offset
                x: panel.margin
                width: host.menuWidth
                height: host.menuHeight
                acceptedButtons: Qt.AllButtons
                onPressed: mouse => { if (mouse.y > panel.bottom) host.close(); }
            }
            Item {
                id: area
                y: glass.offset
                x: panel.margin
                width: host.menuWidth
                height: panel.bottom
                clip: true

                // One edge reveals the page and the glass together.
                SettingsPages {
                    id: pages
                    // One picture while it moves: the glass is large, and drawing the page again on top of it lost
                    // frames in the first third of the way (2026-12-22). Its last touches show as it arrives.
                    layer.enabled: true
                    layer.live: !panel.moving   // not `reveal` here: the page has a function of that name
                    width: parent.width
                    height: host.menuHeight
                    onClosed: host.close()
                }
            }
        }
    }
}
