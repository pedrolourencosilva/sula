import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// The menus of the bar: glass that flows out of it, beside the item clicked. Or of a widget, out of it.
// Nothing exists while closed.
Scope {
    id: host
    readonly property var menus: host   // inside the catcher, `host` is its own
    required property var window   // the bar, or a widget
    property var place: null       // of the widget, on its screen: the menu comes out of it, down or up

    property Item openItem: null       // item whose menu is open (null = closed)
    property Component content: null   // what the menu shows
    readonly property bool open: openItem !== null
    readonly property bool swaps: true   // for its catcher: a left click on a widget goes on to the menu of that one
    readonly property string side: place ? "top" : Place.bar
    readonly property bool upright: Place.isUpright(side)
    // It came by itself (a device that asks to pair): it takes neither the keyboard nor the clicks elsewhere,
    // and shows over a full screen window.
    property bool passive: false

    property var notices: null   // the ones that just arrived, on this screen
    readonly property bool made: loader.item !== null   // on its way, maybe still unseen

    // Where the glass meets the bar, along it, so that the bar's bottom line can bend into its outline.
    readonly property bool joined: reveal.value > 0
    readonly property real joinLeft: loader.item ? loader.item.left + Theme.menuRadius : 0
    readonly property real joinRight: joinLeft + (loader.item?.glassLength ?? 0)
    readonly property real joinCorner: loader.item?.corner ?? 0

    // The item whose menu is made and waits, unseen, for the button to be let go. Making it takes
    // most of the time before it moves.
    property Item coming: null

    property real center: 0

    Binding on center {
        when: (host.open || host.coming !== null) && !(loader.item?.stays ?? false)
        restoreMode: Binding.RestoreNone
        value: {
            const opener = host.openItem ?? host.coming;
            if (!opener) return 0;
            if (host.place) return host.place.x + host.place.width / 2;
            // Read the layout positions so the anchor follows a resize or shift of the opener.
            let at = (host.upright ? opener.height : opener.width) / 2;
            for (let item = opener; item; item = item.parent) at += host.upright ? item.y : item.x;
            return at;
        }
    }

    function prepare(item, component) {
        if (loader.item) return;   // one is open, or still going away
        content = component;
        coming = item;
        Menus.coming = host;
    }
    function abandon() { coming = null; }
    function toggle(item, component) {
        Cove.tap();
        if (openItem === item) { close(); return; }
        passive = false;
        called = false;
        content = component;
        openItem = item;
        Menus.abandon();   // after openItem, which keeps it
        Menus.opened(host);
    }
    function close() { openItem = null; }
    function arrive(item, component) {
        if (open) return;
        coming = null;
        passive = true;
        content = component;
        openItem = item;
        Menus.opened(host);
    }

    // For the shortcuts: opens or closes the menu of `item` when it is called `name` and this
    // bar is on the focused screen, as if it was clicked.
    function answer(asked, name, item, component) {
        if (asked !== name || !item.visible || Hyprland.focusedMonitor !== Hyprland.monitorFor(window.screen)) return;
        toggle(item, component);
        called = open;
    }
    // Opened with the keyboard, the pointer may be over a window, which would keep the keys: the menu has to take them. Not
    // once another screen is in use, as they go on as usual.
    property bool called: false
    readonly property bool here: Hyprland.focusedMonitor === Hyprland.monitorFor(window.screen)

    function offer(ask, name, item, component) {   // to a widget: see Menus.seek
        if (ask.host || ask.name !== name || !item.visible || ask.screen !== window.screen) return;
        ask.host = host;
        ask.item = item;
        ask.content = component;
    }

    Connections {   // one that came by itself waits for its answer
        target: Menus
        function onLeft(screenName) { if (host.open && !host.passive && screenName === host.window.screen?.name) host.close(); }
    }
    Connections {   // the item may leave the bar with its menu open
        target: host.openItem
        function onVisibleChanged() { if (!host.openItem.visible) host.close(); }
    }

    // Moves only once the window can follow (GlassReady), as the settings do: else the first part
    // of the move passes while the window is made, and the glass starts part way down.
    // What was chosen reads the screen (`later` in the menu): the last of the way fades, and is not waited for.
    property bool hurried: false
    onOpenChanged: if (open) hurried = false
    readonly property real tail: hurried ? Math.max(0, Math.min(1, (reveal.value - 0.02) / 0.15)) : 1
    OpenSpring { id: reveal; target: host.open && (loader.item?.ready ?? false) ? 1 : 0 }

    LazyLoader {
        id: catcher
        active: host.open || host.coming !== null || reveal.value > (host.hurried ? 0.02 : 0)   // down to nothing: a tall menu still shows at 0.005
        MenuCatcher { host: menus }
    }

    LazyLoader {
        id: loader
        active: catcher.active

        // A layer and not a popup: only layers can blur just the wallpaper, as the bar
        // does. Otherwise the tone would jump where a window is behind the menu.
        PanelWindow {
            id: panel
            readonly property bool ready: start.ready
            readonly property bool stays: (body.item?.stays ?? false) && Arrange.held === ""   // where it is, while its item moves

            readonly property int curve: Theme.menuRadius
            readonly property int menuWidth: body.item?.implicitWidth ?? 0
            // Along the bar and away from it: with an upright bar the menu comes out sideways, all its height at once.
            readonly property real wide: host.upright ? body.item?.implicitHeight ?? 0 : menuWidth
            readonly property real deep: host.upright ? menuWidth : body.item?.implicitHeight ?? 0
            readonly property real room: host.upright ? screen.height : screen.width
            readonly property real corner: Math.min(curve, menuHeight / 2)   // radius of the corners now
            readonly property real menuHeight: Math.max(0, heightSpring.value * reveal.grown())
            // Where the glass is drawn. It slides when the menu changes.
            readonly property real left: leftSpring.value
            readonly property real glassLength: Math.max(0, widthSpring.value)
            // Beside an upright bar it is centred on its item as it opens; one that grows after that keeps its top.
            property real first: 0
            onWideChanged: if (placing || first === 0) first = wide
            Connections {
                target: host
                function onCenterChanged() { panel.first = panel.wide; }
                function onContentChanged() { Menus.choosing = null; if (!panel.placing) swap.restart(); Qt.callLater(panel.recentre); }
                function onOpenItemChanged() { if (host.open && !panel.placing) swap.restart(); }
            }
            function recentre() { first = wide; }

            // Just opening: the glass takes its place at once instead of sliding there.
            readonly property bool placing: reveal.value < 0.1
            // From one menu to another it is quicker than for what unfolds in it, which goes with its rows
            Timer { id: swap; interval: 300 }
            readonly property real pull: swap.running ? Theme.closeStiffness : Theme.openStiffness
            readonly property real drag: swap.running ? Theme.closeDamping : Theme.openDamping
            MenuSpring {
                id: leftSpring; moves: true; stiffness: panel.pull; damping: panel.drag
                // Even numbers land on whole pixels at 1.5 scale.
                target: {
                    const full = panel.wide + 2 * panel.curve;
                    const half = host.upright ? panel.first / 2 + panel.curve : full / 2;
                    return 2 * Math.round(Math.max(0, Math.min(panel.room - full, host.center - half)) / 2);
                }
                onTargetChanged: if (panel.placing) snap()
            }
            MenuSpring {
                id: widthSpring; moves: true; stiffness: panel.pull; damping: panel.drag
                target: panel.wide
                onTargetChanged: if (panel.placing) snap()
            }

            visible: true
            color: "transparent"
            property bool overFullscreen: false   // the bar is not there: it comes out of the edge
            property bool overEdit: false         // the boxes of "Edit bar & widgets" are in the upper layer: it goes there, over them
            Component.onCompleted: {
                overFullscreen = host.passive && Notices.fullscreenOn(screen);
                overEdit = Arrange.screen === screen.name;
            }
            readonly property real apart: host.place !== null ? 1 : overFullscreen ? 0 : Place.apart
            readonly property bool detached: apart > 0.5
            readonly property int around: Theme.shadowReach + Theme.shadowDrop
            readonly property real reach: Math.min(host.upright ? screen.width : screen.height, Theme.menuMaxHeight + around + Theme.contextPadding)
            implicitWidth: host.upright ? reach : screen.width
            implicitHeight: host.upright ? screen.height : reach

            // Out of a widget: under it, or over it when there is no room. One that grows past the screen moves in.
            property bool above: false
            function choose() {
                const p = host.place, needs = (body.item?.implicitHeight ?? 0) + glass.offset + Theme.widgetGap;
                above = p !== null && screen.height - p.y - p.height < needs && p.y > screen.height - p.y - p.height;
            }
            onReadyChanged: choose()
            readonly property real from: !host.place ? overFullscreen ? 0 : Place.edge(screen)   // where the window is
                : Math.round(above ? Math.max(0, host.place.y + around - height) : Math.min(host.place.y + host.place.height, screen.height - height))
            readonly property real hang: {   // and the glass in it, without its offset
                if (!host.place) return 0;
                const whole = heightSpring.value, p = host.place;
                const top = above ? Math.max(Theme.widgetGap, p.y - glass.offset - whole)
                    : Math.min(p.y + p.height + glass.offset, screen.height - Theme.widgetGap - whole);
                return (above ? top + whole - menuHeight : top) - glass.offset - from;
            }
            readonly property rect at: Place.box(host.side, 0, from, room, reach, screen.width, screen.height)   // on the screen
            margins { top: host.side === "top" ? from : 0; bottom: host.side === "bottom" ? from : 0; left: host.side === "left" ? from : 0; right: host.side === "right" ? from : 0 }
            screen: host.window.screen
            // As long as the bar, so that sliding does not move the window, only the drawing.
            anchors { top: host.side !== "bottom"; bottom: host.side !== "top"; left: host.side !== "right"; right: host.side !== "left" }
            exclusionMode: ExclusionMode.Ignore   // from where the bar ends: a dock that makes room may be beside it
            WlrLayershell.layer: overFullscreen || overEdit ? WlrLayer.Overlay : WlrLayer.Top
            WlrLayershell.namespace: "sula-menu"
            mask: Region { item: area }

            // Takes the keyboard while open, for Escape and for what the menu types in. Only after
            // the first frame: taken as the layer maps, Hyprland drew at half the rate for the
            // first quarter second of the reveal (measured).
            readonly property bool typing: body.item?.wantsKeyboard ?? false
            // One that came by itself takes it only after a click in it, to write, and then keeps it: with no
            // catcher under it, the window under the pointer would take it back.
            property bool wanted: false
            WlrLayershell.keyboardFocus: !host.open || !ready ? WlrKeyboardFocus.None
                : !host.passive ? (host.called && host.here ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
                : wanted && typing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            // While typing, the field has Escape for itself (the Wi-Fi password goes back).
            MenuKeys {
                id: keys
                on: host.open && !host.passive && !panel.typing
                root: body.item
                popup: body.item?.popup ?? null
                onLeave: host.close()
            }

            MenuSpring { id: heightSpring; moves: true; stiffness: panel.pull; damping: panel.drag; target: panel.deep }
            Connections {   // all its height as it shows: it was still growing to it, unseen, since it was made
                target: reveal
                function onTargetChanged() { if (reveal.target > 0) heightSpring.snap(); }
            }

            // The right click menu of what is shown goes with it: it is a window of its own.
            Connections {
                target: host
                function onOpenChanged() {
                    if (!host.open) Menus.choosing = null;   // closed before the end of the blink: it is not chosen
                    if (host.open) { if (body.item?.reopened) body.item.reopened(); return; }
                    host.hurried = !!body.item?.later;
                    if (body.item?.popup) body.item.popup.open = false;
                    if (body.item?.closing) body.item.closing();
                }
            }
            Binding { target: body.item?.popup ?? null; property: "fade"; value: body.opacity }
            Binding {   // a long list may not fit below: growing, it goes up (ListHold)
                target: body.item?.climbs !== undefined ? body.item : null
                property: "climbs"
                value: host.place ? panel.above || host.place.y + host.place.height + Theme.menuListHeight > panel.screen.height
                    : host.side === "bottom" || host.upright && host.center + Theme.menuListHeight > panel.room
            }
            Binding {   // for what draws with the pictures of the glass (Tile), and where the menu is on the screen
                target: body.item?.pane !== undefined ? body.item : null
                property: "pane"
                value: glass.pane
            }
            Binding { target: body.item?.pane !== undefined ? body.item : null; property: "origin"; value: Qt.point(panel.at.x + area.x + body.x, panel.at.y + area.y + body.y) }
            Binding { target: body.item?.apart !== undefined ? body.item : null; property: "apart"; value: panel.apart }   // cut into plates once it is off the bar
            Binding { target: body.item?.popup ?? null; property: "origin"; value: Qt.point(panel.at.x, panel.at.y) }

            ClickGuard {}
            GlassReady { id: start; plate: glass }
            MenuGlass {
                id: glass
                side: host.side
                detached: panel.detached
                apart: panel.apart
                y: panel.hang
                width: parent.width
                height: parent.height - y
                screen: panel.screen
                waits: host.notices?.clears ?? false
                down: panel.from + y
                l: panel.left + panel.curve
                r: l + panel.glassLength
                b: panel.menuHeight
                opacity: reveal.veil() * host.tail
                c: panel.corner
                // Those of the menu, along the bar and away from it
                plates: (body.item?.plates ?? []).map(p => host.upright
                    ? Qt.rect(p.y + body.y, host.side === "right" ? area.width - body.x - p.x - p.width : p.x + body.x, p.height, p.width)
                    : Qt.rect(p.x + body.x, host.side === "bottom" ? area.height - body.y - p.y - p.height : p.y + body.y, p.width, p.height))
            }

            Item {
                id: area
                readonly property rect at: Place.box(host.side, panel.left + panel.curve, glass.offset + (host.place ? panel.hang : 0),
                    panel.glassLength, panel.menuHeight, panel.width, panel.height)
                x: at.x; y: at.y; width: at.width; height: at.height
                clip: true
                HoverHandler {   // the pointer takes over from the arrows, once it really moves. Not over the menu: there it takes the hover from it
                    property point last: Qt.point(-1, -1)
                    onPointChanged: {
                        const now = point.scenePosition;
                        if (hovered && last.x >= 0 && (now.x !== last.x || now.y !== last.y)) keys.pointerMoved();
                        last = Qt.point(now.x, now.y);
                    }
                }

                Crossfade {   // another menu: from one to the other
                    id: body
                    // It stays where it will be, uncovered from the side of the bar
                    y: panel.above || host.side === "bottom" ? panel.menuHeight - heightSpring.value : 0
                    x: host.side === "right" ? panel.menuHeight - heightSpring.value : 0
                    content: host.content
                    opacity: Math.max(start.unseen, reveal.words())
                }
                Item {   // above it, or a field that takes the press hides it
                    anchors.fill: parent
                    PointHandler { onActiveChanged: if (active && panel.typing) panel.wanted = true }
                }
            }
        }
    }
}
