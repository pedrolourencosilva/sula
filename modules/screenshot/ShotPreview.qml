import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common
import qs.modules.menus
import qs.pieces
import qs.common.options
import qs.services
import qs.common.state

// The screenshot that was just taken (common/state/Shot.qml): it shrinks from where it was to a corner of its screen, and
// waits there. Two windows: one as large as the screen, only while it moves, and a small one for the rest, so that a
// 4K buffer is not held for the seconds it stays. A click edits it, a drag takes it to an app, or out by the near edge
// (and on, to an app on the screen past that edge).
Scope {
    id: preview
    property bool flying: false
    property bool arrived: false
    property bool landed: false   // and its file is there
    property bool nested: false   // the small window has drawn a frame
    readonly property var screen: Shot.screen

    Connections {
        target: Shot
        function onGone() { preview.flying = false; preview.arrived = false; preview.landed = false; preview.nested = false; }
        function onHereChanged() { preview.nested = false; if (Shot.here) { preview.arrived = false; preview.landed = false; preview.flying = true; } }
    }
    // Where it ends up, on the screen: past the dock when that is on the same side, or so long that it gets there.
    function corner(size) {
        const s = screen, far = Options.dockEnabled ? Theme.dockFloat + Theme.dockHeight : 0;
        const row = Dock.keys.length * Theme.dockSlot + Theme.dockGap + 2 * Theme.dockPadding;
        const beside = Place.dockUpright ? far : 0;
        const over = !Place.dockUpright && (s.width + row) / 2 > s.width - size.width - 2 * Shot.margin ? far : 0;
        return Qt.point(Shot.atLeft ? Shot.margin + beside : s.width - size.width - Shot.margin - beside,
            Shot.atTop ? Shot.margin + over : s.height - size.height - Shot.margin - over);
    }

    LazyLoader {
        active: Shot.here && Shot.backed && preview.flying && preview.screen !== null
        PanelWindow {
            id: sky
            screen: preview.screen
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-shot-flight"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}

            ShotCard {
                id: bird
                readonly property point to: preview.corner(small)
                readonly property real at: way.value
                ratio: sky.screen?.devicePixelRatio ?? 1
                whole: true
                Component.onCompleted: if (Shot.awaited) taken = sky.screen   // for all the way, also once the file comes
                rested: Math.max(0, at)
                x: region.x + (to.x - region.x) * at
                y: region.y + (to.y - region.y) * at
                width: region.width + (small.width - region.width) * at
                height: region.height + (small.height - region.height) * at
                opacity: Shot.returning || at > 0 ? 1 : 0.0015   // drawn unseen first; then it is what is under it
                onFailedChanged: if (failed) Shot.drop()
            }
            Binding { target: Shot; property: "aloft"; value: bird.ready && way.value > 0 }
            property bool drawn: false
            Connections {
                target: bird.Window.window
                enabled: !sky.drawn && bird.ready
                function onFrameSwapped() { sky.drawn = true; }
            }
            Spring {   // once both windows have drawn: the first frame of each is slow
                id: way; moves: true
                target: sky.drawn && preview.nested ? 1 : 0
                onRunningChanged: if (!running && target === 1) preview.arrived = true
            }
        }
    }

    LazyLoader {
        active: Shot.here && (Shot.backed || Shot.settled) && preview.screen !== null
        PanelWindow {
            id: nest
            readonly property int room: Theme.menuShadowReach + Theme.menuShadowDrop   // for the shadow
            readonly property point at: preview.corner(card.small)
            // From the edge of the screen, so that it can go out by it.
            readonly property int beside: Shot.atLeft ? at.x : (screen?.width ?? 0) - at.x - card.small.width
            readonly property int under: Shot.atTop ? at.y : (screen?.height ?? 0) - at.y - card.small.height
            readonly property int wide: beside + card.small.width + room
            readonly property int high: under + card.small.height + room
            screen: preview.screen
            color: "transparent"
            anchors { top: Shot.atTop; bottom: !Shot.atTop; left: Shot.atLeft; right: !Shot.atLeft }
            implicitWidth: wide
            implicitHeight: high
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-shot-preview"
            WlrLayershell.keyboardFocus: menu.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None   // its grab gives it the keys; Exclusive ends the grab
            MenuShortcuts { on: menu.open; onPressed: name => menu.take(name) }
            mask: Region { item: preview.landed && !Shot.leaving ? card : null }

            // The large window goes once this one has drawn it.
            Connections {
                target: card.Window.window
                enabled: preview.landed && preview.flying
                function onFrameSwapped() { preview.flying = false; Shot.settled = true; }
            }
            Connections {
                target: card.Window.window
                enabled: !preview.nested
                function onFrameSwapped() { preview.nested = true; }
            }

            function neighbour(y) {   // whether a screen goes on past the near edge, there
                const s = screen, edge = Shot.atLeft ? s.x : s.x + s.width, at = s.y + (Shot.atTop ? 0 : s.height - high) + y;
                return Quickshell.screens.some(one => one !== s && Math.abs((Shot.atLeft ? one.x + one.width : one.x) - edge) < 2
                    && at >= one.y && at < one.y + one.height);
            }
            readonly property bool open: Shot.here && preview.landed
            function spot() {   // on the screen, of the image, not of the plate it may be on
                const on = card.image.mapToItem(null, 0, 0);
                return Qt.rect(menu.origin.x + on.x, menu.origin.y + on.y, card.image.width, card.image.height);
            }
            function edit() { Cove.tap(); Shot.edit(spot(), nest.high); }
            // The menu takes the pointer, and this window is not told that it left: until it moves here again, it is not here.
            property bool lost: false
            readonly property bool lit: open && !Shot.leaving && (!lost && (mouse.containsMouse || tack.containsMouse || dots.containsMouse) || menu.open)
            Binding { target: Shot; property: "held"; value: nest.lit || mouse.pressed || Shot.editing }
            Timer {
                interval: Notices.popupDuration * 1000
                running: nest.open && !Shot.held && !Shot.leaving
                onTriggered: Shot.leave()
            }
            Connections { target: Shot; function onLeavingChanged() { if (Shot.leaving) menu.open = false; } }

            Spring {   // out by the near edge; the hand moves it too
                id: out; moves: true
                target: Shot.leaving ? nest.wide : 0
                onValueChanged: if (Shot.leaving && value > nest.wide - 2) Qt.callLater(Shot.drop)
                function hold(to) { stop(); velocity = 0; value = Math.max(0, to); }
            }

            ClickGuard {}
            ShotCard {
                id: card
                readonly property bool lands: preview.arrived && ready
                onLandsChanged: if (lands) preview.landed = true
                x: (Shot.atLeft ? nest.beside - out.value : nest.room + out.value)
                y: Shot.atTop ? nest.under : nest.room
                width: small.width
                height: small.height
                ratio: nest.screen?.devicePixelRatio ?? 1
                opacity: preview.landed ? 1 : 0.0015

                Rectangle {   // the image steps back for the buttons
                    anchors.fill: parent
                    color: Theme.background
                    opacity: glow.value
                    Spring { id: glow; target: nest.lit ? 1 : 0 }
                }
                MouseArea {
                    id: mouse
                    onEntered: if (carry.picture.toString() === "") card.image.grabToImage(result => carry.picture = result.url)   // what the pointer carries
                    property point from
                    property bool sliding: false
                    property real speed: 0
                    property real last: 0
                    property real when: 0
                    anchors.fill: parent
                    hoverEnabled: true
                    readonly property bool onEdit: containsMouse && edit.contains(mapToItem(edit, mouseX, mouseY))   // a button on what is dragged
                    cursorShape: sliding && pressed ? Qt.ClosedHandCursor : onEdit ? Qt.ArrowCursor : Qt.OpenHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    preventStealing: true
                    function toEdge(x) { return Shot.atLeft ? -x : x; }
                    // With the menu open, a press closes it, and the right button opens it again, there. Not when it is let go: as the
                    // grab ends, Hyprland gives the pointer back to the window behind, and that never gets here.
                    property bool closing: false
                    onPressed: e => {
                        closing = menu.open;
                        menu.open = false;
                        if (closing && e.button === Qt.RightButton) menu.ask(mapToItem(null, e.x, e.y), false);
                        from = mapToItem(null, e.x, e.y);
                        sliding = false;
                    }
                    onPositionChanged: e => {
                        nest.lost = false;
                        if (closing || !(e.buttons & Qt.LeftButton) || carry.Drag.active) return;
                        const now = mapToItem(null, e.x, e.y), dx = toEdge(now.x - from.x), dy = Math.abs(now.y - from.y);
                        if (!sliding && Math.max(Math.abs(dx), dy) < 8) return;
                        if (!sliding && dx > dy) { sliding = true; last = dx; when = Date.now(); speed = 0; }
                        if (sliding) {
                            const time = Math.max(1, Date.now() - when);
                            const step = dx - last;
                            speed = step / time * 1000;
                            last = dx;
                            when = Date.now();
                            out.hold(dx);
                            // About to go out to another screen: from here it is taken to an app. It cannot wait for the
                            // edge, past which Hyprland gives the pointer to what is there.
                            const left = Shot.atLeft ? now.x : nest.wide - now.x;
                            if (left > Math.max(24, 3 * Math.abs(step)) || !nest.neighbour(now.y)) return;
                            sliding = false;
                            nest.lost = true;   // it is not told that the pointer left
                            carry.crossed = Date.now();
                        }
                        carry.Drag.active = true;
                    }
                    onReleased: e => {
                        if (!sliding) return;
                        if (Date.now() - when > 80) speed = 0;   // held still before it was let go
                        out.velocity = speed;
                        if (out.value > card.width * 0.35 || speed > 600) { Cove.tap(); Shot.leave(); }
                        out.start();
                    }
                    onClicked: e => {
                        if (sliding || closing) { sliding = false; return; }
                        if (e.button === Qt.MiddleButton) { Cove.tap(); Shot.leave(); }
                        else if (e.button === Qt.RightButton) menu.ask(mapToItem(null, e.x, e.y), false);
                        else nest.edit();
                    }
                }
                Item {   // what an app is given
                    id: carry
                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction
                    Drag.mimeData: ({ "text/uri-list": Shot.url + "\r\n" })
                    Drag.imageSource: picture
                    property url picture
                    Drag.onDragStarted: Shot.lent = true
                    property real crossed: 0   // when it was taken on to another screen
                    Drag.onDragFinished: action => {
                        // Let go at once with nobody to take it, it was thrown out by the edge
                        const thrown = Date.now() - crossed < 300;
                        crossed = 0;
                        out.velocity = thrown ? mouse.speed : 0;
                        if (action !== Qt.IgnoreAction || thrown) Shot.leave();
                        out.start();
                    }
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    opacity: glow.value
                    scale: 0.9 + 0.1 * glow.value
                    Pill { id: edit; text: "Edit"; path: Icons.edit; mouse: mouse }
                    Pill {
                        path: Icons.pin
                        mouse: tack
                        MouseArea {
                            id: tack
                            anchors.fill: parent
                            hoverEnabled: true
                            onContainsMouseChanged: label.hover(containsMouse)
                            onPositionChanged: nest.lost = false
                            onPressed: menu.open = false
                            onClicked: { Cove.tap(); label.press(null); Shot.pin(nest.spot()); }
                        }
                        Tip { id: label; item: tack; text: "Pin"; side: Shot.atTop ? "top" : "bottom" }
                    }
                    Pill {
                        path: Icons.more
                        mouse: dots
                        MouseArea {
                            id: dots
                            anchors.fill: parent
                            hoverEnabled: true
                            onPositionChanged: nest.lost = false
                            property bool closing: false
                            onPressed: closing = menu.open
                            onClicked: {   // against the button
                                if (closing) menu.open = false;
                                else menu.ask(mapToItem(null, width / 2, Shot.atTop ? height + menu.gap : -menu.gap), true);
                            }
                        }
                    }
                }
            }

            ContextMenu {
                id: menu
                area: nest.contentItem
                origin: Qt.point(Shot.atLeft ? 0 : (nest.screen?.width ?? 0) - nest.wide, Shot.atTop ? 0 : (nest.screen?.height ?? 0) - nest.high)
                side: Shot.atTop ? "top" : "bottom"
                title: "Screenshot"
                symbol: Icons.image
                symbols: ({ "Open": Icons.openIn, "Copy": Icons.copy, "Show in folder": Icons.folder, "Save": Icons.save, "Delete": Icons.remove })
                commands: Shot.commands
                readonly property int gap: 8
                function ask(at, middle) {
                    Menus.opened(closer);
                    next(() => {
                        centred = middle;
                        nest.lost = true;
                        show(at.x, at.y);
                    });
                }
                onChosen: command => Shot.run(command)
            }
            QtObject {   // for the other menus: one at a time
                id: closer
                readonly property bool open: menu.open
                function close() { menu.waiting = null; menu.open = false; }
            }
            DesktopCatcher { id: desk; screen: nest.screen; active: menu.open; onPressed: menu.open = false }
            HyprlandFocusGrab {
                active: menu.open
                windows: [nest, menu, desk.item].filter(window => window)
                onCleared: menu.open = false
            }
        }
    }

    component Pill: Rectangle {
        id: pill
        property string text: ""
        property string path: ""
        property MouseArea mouse
        width: text ? words.implicitWidth + 30 + Theme.smallIconSize : height
        height: Theme.settingsAction
        radius: height / 2
        color: Theme.ink(0.92, 0.92, 0)   // white with every material: the image is dimmed under it
        scale: push.factor
        opacity: push.shade
        PressSpring { id: push; held: pill.mouse?.pressed ?? false; contentSize: pill.width }
        Icon {
            id: symbol
            x: pill.text ? 12 : (parent.width - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            path: pill.path
            size: Theme.smallIconSize
            color: Theme.dark
        }
        Label { id: words; anchors { left: symbol.right; leftMargin: 6; verticalCenter: parent.verticalCenter } text: pill.text; color: Theme.dark; font.weight: Theme.strongWeight }
    }
}
