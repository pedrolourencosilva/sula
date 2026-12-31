import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common
import qs.modules.menus
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// The settings as a menu: glass that comes out of the bar at the mark, as the other menus do at their item, one piece with it, as
// large as the window. It closes as a menu does: a click outside, the mark, Escape, its cross or
// another menu. Once opened it stays made (Settings.kept), hidden: making it again took half of the time before it moved.
Scope {
    id: host
    readonly property var panelHost: host   // inside the catcher, `host` is its own
    required property var window   // the bar
    required property Item opener  // sula's mark

    property bool open: false
    readonly property Item openItem: open ? opener : null   // as in MenuHost: the bars leave it open

    // On a screen too small for it, it gives way.
    readonly property int menuWidth: Math.min(Theme.settingsWindowWidth, window.screen.width - 2 * Theme.menuRadius - (upright ? Theme.barHeight + Theme.contextPadding : 0))
    readonly property int menuHeight: Math.min(Theme.settingsWindowHeight, window.screen.height - (upright ? 2 * Theme.menuRadius : Theme.barHeight + Theme.shadowReach + Theme.contextPadding))
    readonly property bool upright: Place.upright
    readonly property real wide: upright ? menuHeight : menuWidth   // along the bar
    readonly property real deep: upright ? menuWidth : menuHeight   // and away from it

    property var notices: null   // as in MenuHost
    readonly property bool made: shows && loader.item !== null && !idle

    // Where the glass meets the bar.
    readonly property bool joined: reveal.value > 0
    readonly property real joinLeft: {
        let at = -wide / 2;   // centred on the mark, as far as the screen lets it: see MenuHost
        if (opener) at += (upright ? opener.height : opener.width) / 2;
        for (let item = opener; item; item = item.parent) at += upright ? item.y : item.x;
        const last = (upright ? window.screen.height : window.screen.width) - wide - Theme.menuRadius;
        return 2 * Math.round(Math.max(Theme.menuRadius, Math.min(last, at)) / 2);   // whole pixels at a scale of 1.5
    }
    readonly property real joinRight: joinLeft + wide
    readonly property real joinCorner: loader.item?.corner ?? 0

    // Made as the button goes down and unseen until it is let go, as in MenuHost.
    property bool coming: false
    // The pointer rests on the mark: made then, unseen, as making it and its first frame stop everything for 110 ms (measured), and the press
    // with it. The picture its glass has of the screen is still taken as the button goes down.
    property bool near: false
    readonly property bool idle: near && !open && !coming
    function expect() {
        apart.stop();
        if (shows || Settings.windowed || Arrange.editing) return;
        if (!Settings.open) Settings.select("appearance");
        near = true;
    }
    function unexpect() { apart.restart(); }
    Timer { id: apart; interval: 400; onTriggered: host.near = false }
    function prepare() {
        if (shows && !near || Settings.windowed) return;
        if (!Settings.open) Settings.select("appearance");
        make();
    }
    function make() {
        coming = true;
        Menus.coming = host;
    }
    function abandon() { coming = false; }
    // Opened with the keyboard, the pointer may be over a window, which would keep the keys: see MenuHost
    property bool called: false
    readonly property bool here: Hyprland.focusedMonitor === Hyprland.monitorFor(window.screen)
    function call() {
        toggle();
        called = open;
    }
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
    function close() { open = false; called = false; }
    Connections { target: Menus; function onLeft(screenName) { if (host.open && screenName === host.window.screen?.name) host.close(); } }

    Connections {   // something in them was found in the launcher: here, or on the first bar when that screen has none
        target: Settings
        function onSummoned() {
            const bar = Menus.bars.find(w => Hyprland.monitorFor(w.screen) === Hyprland.focusedMonitor) ?? Menus.bars[0];
            if (!Settings.windowed && bar === host.window && !host.open) { host.show(); host.called = true; }
        }
    }
    Connections {   // the launcher and the wallpaper picker take the bar's place
        target: Launch
        function onOpenChanged() { if (Launch.open) host.close(); }
    }

    // The folder chooser is a window, which would open under the menu: it goes up for it, and comes
    // down again on the same page.
    property bool away: false
    // The same while the bar is edited: up into the bar, and down again at Done. Kept meanwhile, with the picture
    // its glass has from before the dark: made again, it waited for the dark to go and came with a stutter.
    property bool aside: false   // until it is back: the dark waits for it (EditShade)
    // It goes up once the desktop has covered the windows: with them still in sight, the first five frames, the fastest,
    // came at half the rate (measured).
    property bool waiting: false
    Timer { id: late; interval: 150; onTriggered: host.leave() }
    function leave() { if (waiting) { waiting = false; close(); } }
    property bool dark: false    // some of the dark is still on this screen
    readonly property bool back: open && reveal.value > 0.99
    onBackChanged: if (back) aside = false
    onOpenChanged: { if (open) near = false; if (!open && !Arrange.editing) aside = false; }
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

    // The bar goes to another side: back into it first, and out of it again there, on the same page. Made unseen while the
    // bar comes in, it comes out once bar and dock are still: with them moving, its first five frames were uneven (measured).
    property bool following: false
    Connections {
        target: Place
        function onTurningChanged() {
            if (Place.turning && host.open) { host.following = true; Place.held = true; host.close(); }
            else if (!Place.turning && host.following) host.make();   // not prepare(), which goes to the first page
        }
        function onStillChanged() { if (Place.still && host.following) { host.following = false; host.show(); } }
    }
    readonly property bool gone: reveal.value < 0.02
    onGoneChanged: if (gone && following) Place.held = false

    // On the screen, or about to be. When it is not, its window is hidden.
    readonly property bool shows: open || coming || near || aside || reveal.value > 0
    onShowsChanged: if (!shows && !Settings.windowed && !Place.turning) Settings.kept = host
    Connections { target: Place; function onTurningChanged() { if (Place.turning && Settings.kept === host) Settings.kept = null; } }   // its window is of the other side
    Component.onDestruction: if (Settings.kept === host) Settings.kept = null
    OpenSpring { id: reveal; target: host.open && (loader.item?.ready ?? false) ? 1 : 0 }

    LazyLoader {
        id: catcher
        active: host.shows
        MenuCatcher { host: panelHost }
    }

    LazyLoader {
        id: loader
        active: catcher.active || Settings.kept === host

        PanelWindow {
            id: panel
            // Let Qt create the surface and its render layers before the edge starts moving.
            readonly property bool ready: start.ready
            // For the shadow, as far as the screen goes: beside the mark there is little, past the other end all of it
            readonly property real margin: Math.min(host.joinLeft, Theme.shadowReach + Theme.shadowDrop)
            readonly property real marginAfter: Math.min((host.upright ? screen.height : screen.width) - host.joinRight, Theme.shadowReach + Theme.shadowDrop)
            readonly property real bottom: Math.max(0, reveal.grown() * host.deep)
            readonly property real corner: Math.min(Theme.menuRadius, bottom / 2)
            readonly property bool moving: ready && reveal.value <= 0.98   // from just before: fewer frames lost

            // Only once the catcher is on the screen: before it, it would lie under it and get no clicks
            visible: catcher.active && (catcher.item?.backingWindowVisible ?? false)
            onVisibleChanged: if (visible) pages.wake(); else { start.reset(); pages.rest(); }
            color: "transparent"
            screen: host.window.screen
            anchors { top: Place.bar !== "bottom"; bottom: Place.bar === "bottom"; left: Place.bar !== "right"; right: Place.bar === "right" }
            readonly property real from: Place.edge(screen)
            margins {
                top: host.upright ? host.joinLeft - margin : from
                bottom: from
                left: host.upright ? from : host.joinLeft - margin
                right: from
            }
            readonly property real length: host.wide + margin + marginAfter
            readonly property real reach: host.deep + Theme.shadowReach + Theme.shadowDrop + Theme.contextPadding
            implicitWidth: host.upright ? reach : length
            readonly property bool detached: Place.apart > 0.5
            implicitHeight: host.upright ? length : reach
            exclusionMode: ExclusionMode.Ignore   // from where the bar ends
            WlrLayershell.namespace: "sula-menu"   // to share its blur rule
            WlrLayershell.layer: host.aside || host.dark || Arrange.near === host.window.screen.name ? WlrLayer.Overlay : WlrLayer.Top   // over the dark of the editing
            // The keyboard only after the first frame: taken as the layer maps, Hyprland drew at half
            // the rate for the first quarter second of the reveal (measured).
            WlrLayershell.keyboardFocus: !host.open || !ready ? WlrKeyboardFocus.None
                : host.called && host.here ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
            mask: Region { item: host.open ? footprint : null }

            Shortcut { sequence: "Escape"; onActivated: if (!pages.dismiss()) host.close() }
            ClickGuard {}
            GlassReady { id: start; plate: glass; frames: 2; held: host.idle }   // large: with one, it lost a frame more

            MenuGlass {
                id: glass
                detached: panel.detached
                apart: Place.apart
                high: true
                keepsPicture: true
                waits: host.idle || !host.shows || (host.notices?.clears ?? false)
                diffuseBevel: true
                anchors.fill: parent
                screen: panel.screen
                across: host.joinLeft - panel.margin
                l: panel.margin
                r: l + host.wide
                b: panel.bottom
                opacity: reveal.veil()
                c: panel.corner
                plates: panel.detached ? Place.plates(Place.bar, pages.plates, host.menuWidth, host.menuHeight) : []   // the side and the page
                fade: Math.min(b, Theme.menuMaxHeight / 2)   // as dense as a menu where the text is
            }
            // Keep the Wayland input region fixed during the reveal. Clicks in the
            // part the glass has not reached still close the menu.
            MouseArea {
                id: footprint
                readonly property rect at: Place.box(Place.bar, panel.margin, glass.offset, host.wide, host.deep, panel.width, panel.height)
                x: at.x; y: at.y; width: at.width; height: at.height
                acceptedButtons: Qt.AllButtons
                onPressed: mouse => { if (Place.awayOf(Place.bar, mouse.x, mouse.y, width, height) > panel.bottom) host.close(); }
            }
            Item {
                id: area
                readonly property rect at: Place.box(Place.bar, panel.margin, glass.offset, host.wide, panel.bottom, panel.width, panel.height)
                x: at.x; y: at.y; width: at.width; height: at.height
                clip: true
                opacity: reveal.veil()

                // One edge reveals the page and the glass together.
                SettingsPages {
                    id: pages
                    plated: panel.detached
                    // One picture while it moves: the glass is large, and drawing the page again on top of it lost
                    // frames in the first third of the way. Its last touches show as it arrives.
                    layer.enabled: true
                    layer.live: !panel.moving   // not `reveal` here: the page has a function of that name
                    x: Place.bar === "right" ? parent.width - width : 0   // uncovered from the side of the bar
                    y: Place.bar === "bottom" ? parent.height - height : 0
                    width: host.menuWidth
                    height: host.menuHeight
                    onClosed: host.close()
                }
            }
        }
    }
}
