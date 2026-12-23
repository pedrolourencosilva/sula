import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common

// The menus of the bar: glass that flows down from it, under the item clicked. Or of a widget, out of it.
// Nothing exists while closed.
Scope {
    id: host
    readonly property var menus: host   // inside the catcher, `host` is its own
    required property var window   // the bar, or a widget
    property var place: null       // of the widget, on its screen: the menu comes out of it, down or up

    property Item openItem: null       // item whose menu is open (null = closed)
    property Component content: null   // what the menu shows
    readonly property bool open: openItem !== null
    // It came by itself (a device that asks to pair): it takes neither the keyboard nor the clicks elsewhere,
    // and shows over a full screen window.
    property bool passive: false

    // Where the glass meets the bar, so that the bar's bottom line can bend into its outline.
    readonly property bool joined: reveal.value > 0
    readonly property real joinLeft: loader.item ? loader.item.left + Theme.menuRadius : 0
    readonly property real joinRight: joinLeft + (loader.item?.glassWidth ?? 0)
    readonly property real joinCorner: loader.item?.corner ?? 0

    // The item whose menu is made and waits, unseen, for the button to be let go. Making it takes
    // most of the time before it moves.
    property Item coming: null

    property real center: 0

    Binding on center {
        when: host.open || host.coming !== null
        restoreMode: Binding.RestoreNone
        value: {
            const opener = host.openItem ?? host.coming;
            if (!opener) return 0;
            if (host.place) return host.place.x + host.place.width / 2;
            // Read the layout positions so the anchor follows a resize or shift of the opener.
            let x = opener.width / 2;
            for (let item = opener; item; item = item.parent) x += item.x;
            return x;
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
        if (open && content !== component) { appear.value = 0; appear.velocity = 0; appear.start(); }   // another menu: its content fades in
        passive = false;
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
    }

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
    Spring { id: reveal; target: host.open && (loader.item?.ready ?? false) ? 1 : 0 }
    Spring { id: appear; target: 1 }

    LazyLoader {
        id: catcher
        active: host.open || host.coming !== null || reveal.value > 0   // down to nothing: a tall menu still shows at 0.005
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

            readonly property int curve: Theme.menuRadius
            readonly property int menuWidth: body.item?.implicitWidth ?? 0
            readonly property real corner: Math.min(curve, menuHeight / 2)   // radius of the corners now
            readonly property real menuHeight: Math.max(0, heightSpring.value * reveal.value)
            // Where the glass is drawn. It slides when the menu changes.
            readonly property real left: leftSpring.value
            readonly property real glassWidth: Math.max(0, widthSpring.value)

            // Just opening: the glass takes its place at once instead of sliding there.
            readonly property bool placing: reveal.value < 0.1
            Spring {
                id: leftSpring
                // Even numbers land on whole pixels at 1.5 scale.
                target: {
                    const full = panel.menuWidth + 2 * panel.curve;
                    return 2 * Math.round(Math.max(0, Math.min(host.window.screen.width - full, host.center - full / 2)) / 2);
                }
                onTargetChanged: if (panel.placing) snap()
            }
            Spring {
                id: widthSpring
                target: panel.menuWidth
                onTargetChanged: if (panel.placing) snap()
            }

            visible: true
            color: "transparent"
            property bool overFullscreen: false   // the bar is not there: it comes out of the edge
            property bool overEdit: false         // the boxes of "Edit desktop" are in the upper layer: it goes there, over them
            Component.onCompleted: {
                overFullscreen = host.passive && Notices.fullscreenOn(screen);
                overEdit = Arrange.screen === screen.name;
            }
            readonly property bool detached: host.place !== null || Options.detachedMenus && !overFullscreen
            readonly property int around: Theme.shadowReach + Theme.shadowDrop
            implicitHeight: Math.min(screen.height, Theme.menuMaxHeight + around + glass.offset)

            // Out of a widget: under it, or over it when there is no room. One that grows past the screen moves in.
            property bool above: false
            function choose() {
                const p = host.place, needs = (body.item?.implicitHeight ?? 0) + glass.offset + Theme.widgetGap;
                above = p !== null && screen.height - p.y - p.height < needs && p.y > screen.height - p.y - p.height;
            }
            onReadyChanged: choose()
            readonly property real from: !host.place ? overFullscreen ? 0 : Theme.barHeight   // where the window is
                : Math.round(above ? Math.max(0, host.place.y + around - height) : Math.min(host.place.y + host.place.height, screen.height - height))
            readonly property real hang: {   // and the glass in it, without its offset
                if (!host.place) return 0;
                const whole = heightSpring.value, p = host.place;
                const top = above ? Math.max(Theme.widgetGap, p.y - glass.offset - whole)
                    : Math.min(p.y + p.height + glass.offset, screen.height - Theme.widgetGap - whole);
                return (above ? top + whole - menuHeight : top) - glass.offset - from;
            }
            margins.top: host.place ? from : 0
            screen: host.window.screen
            // As wide as the bar, so that sliding does not move the window, only the drawing.
            anchors { top: true; left: true; right: true }
            exclusionMode: overFullscreen || host.place ? ExclusionMode.Ignore : ExclusionMode.Normal   // starts where the bar ends
            exclusiveZone: 0
            WlrLayershell.layer: overFullscreen || overEdit ? WlrLayer.Overlay : WlrLayer.Top
            WlrLayershell.namespace: "sula-menu"
            mask: Region { item: area }

            // Takes the keyboard while open, for Escape and for what the menu types in. Only after
            // the first frame: taken as the layer maps, Hyprland drew at half the rate for the
            // first quarter second of the reveal (measured 2026-12-21).
            readonly property bool typing: body.item?.wantsKeyboard ?? false
            // One that came by itself takes it only after a click in it, to write, and then keeps it: with no
            // catcher under it, the window under the pointer would take it back.
            property bool wanted: false
            WlrLayershell.keyboardFocus: !host.open || !ready ? WlrKeyboardFocus.None
                : !host.passive ? WlrKeyboardFocus.OnDemand
                : wanted && typing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            // While typing, the field has Escape for itself (the Wi-Fi password goes back).
            Shortcut { sequence: "Escape"; enabled: !panel.typing; onActivated: host.close() }

            Spring { id: heightSpring; target: body.item?.implicitHeight ?? 0 }

            // The right click menu of what is shown goes with it: it is a window of its own.
            Connections {
                target: host
                function onOpenChanged() {
                    if (host.open) { if (body.item?.reopened) body.item.reopened(); return; }
                    if (body.item?.popup) body.item.popup.open = false;
                    if (body.item?.closing) body.item.closing();
                }
            }
            Binding { target: body.item?.popup ?? null; property: "fade"; value: body.opacity }
            Binding { target: body.item?.popup ?? null; property: "origin"; value: Qt.point(0, panel.from); when: host.place !== null }

            ClickGuard {}
            GlassReady { id: start; plate: glass }
            MenuGlass {
                id: glass
                detached: panel.detached
                y: panel.hang
                width: parent.width
                height: parent.height - y
                offset: host.place ? Theme.contextPadding : detached ? Options.menuOffset : 0
                screen: panel.screen
                down: panel.from + y
                l: panel.left + panel.curve
                r: l + panel.glassWidth
                b: panel.menuHeight
                c: panel.corner
            }

            Item {
                id: area
                y: glass.y + glass.offset
                x: panel.left + panel.curve
                width: panel.glassWidth
                height: panel.menuHeight
                clip: true

                Loader {
                    id: body
                    y: panel.above ? panel.menuHeight - heightSpring.value : 0   // uncovered from below
                    sourceComponent: host.content
                    opacity: Math.max(0, Math.min(1, reveal.value * 1.6 - 0.6)) * Math.max(0, Math.min(1, appear.value))
                }
                Item {   // above it, or a field that takes the press hides it
                    anchors.fill: parent
                    PointHandler { onActiveChanged: if (active && panel.typing) panel.wanted = true }
                }
            }
        }
    }
}
