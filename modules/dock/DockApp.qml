import QtQuick
import QtQuick.Effects
import qs.common
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// One app in the dock: its icon, its mark under it, and what a click, a drag and the wheel do on it.
Item {
    id: app
    required property var dock           // the DockWindow it is in
    required property string modelData
    readonly property string key: modelData
    readonly property int index: dock.keys.indexOf(key)   // -1: on its way out
    readonly property var windows: Dock.windows(key)
    readonly property bool focused: windows.some(w => w.activated)
    readonly property bool held: dock.dragged === key
    property real hand: 0   // where it is held

    property bool born: false
    function begin() { born = true; }
    Component.onCompleted: Qt.callLater(app.begin)   // not called if it is already gone
    Spring { id: size; target: app.born && app.index >= 0 ? 1 : 0; onRunningChanged: app.leave() }
    function leave() { if (index < 0 && !size.running && size.value < 0.01) dock.shown = dock.shown.filter(k => k !== key); }

    HandSpring { id: spot; moves: true }
    readonly property real goal: index >= 0 ? dock.offset(index) - dock.length / 2 : spot.target
    onGoalChanged: spot.target = goal

    readonly property real rest: (held ? hand : spot.value) * dock.squeeze
    readonly property real bigger: dock.growth(rest)
    readonly property real room: Theme.dockSlot * dock.squeeze / 2
    readonly property real first: dock.moved(rest - room)
    readonly property real length: dock.moved(rest + room) - first   // up to the next one
    readonly property rect at: dock.box(dock.middle + first, 0, length, dock.areaDepth)
    x: at.x; y: at.y; width: at.width; height: at.height
    z: held ? 1 : 0
    function box(away, length, depth) { return Place.box(dock.side, (app.length - length) / 2, away, length, depth, width, height); }

    Item {
        id: picture
        readonly property real rise: up.value * Theme.dockLift
        readonly property real over: Theme.dockEdge + dock.iconSize * (1 + app.bigger) / 2   // its middle, unfolded
        readonly property real away: dock.mix(Theme.dockEdge / 2, over) + rise + dock.raised
        readonly property rect at: app.box(away - width / 2, width, width)
        x: at.x; y: at.y
        // As large as it gets, to be sharp there too
        width: Math.round(Theme.dockIcon * Theme.dockZoom)
        height: width
        visible: dock.spread > 0.02
        opacity: dock.iconsSeen * Math.max(0, Math.min(1, size.value))
        scale: dock.mix(0.3, 1) * Math.max(0, size.still(1)) * (1 + app.bigger) * (1 + knock.value) * dock.iconSize / width * push.factor
        PressSpring { id: push; held: mouse.pressed; contentSize: dock.iconSize * (1 + app.bigger) }
        Spring { id: up; moves: true; target: app.held || (!Accessibility.reduceMotion && !dock.zooms && dock.pointed === app.key && dock.grown) ? 1 : 0 }
        Spring { id: knock; moves: true }   // a push inwards when it opens the app, and back

        AppIcon {
            id: image
            anchors.fill: parent
            source: Dock.icon(app.key)
            asynchronous: true
            mipmap: true
            // With no glass, a shadow keeps them apart from the wallpaper. Drawn once at this
            // size: growing only scales it, so it costs nothing while they move.
            layer.enabled: Dock.plate < 1
            layer.smooth: true
            layer.mipmap: true
            layer.effect: DockShadow { strength: 1 - Dock.plate }
        }
        Icon { visible: image.source.toString() === ""; anchors.centerIn: parent; path: Icons.apps; size: parent.width * 0.8 }
    }

    // A thin white line has to show on a white wallpaper. Not a DockShadow: that needs layers of its
    // own for each mark, on every screen, and this is worked out in one pass.
    RectangularShadow {
        anchors.fill: mark
        radius: mark.radius
        blur: 10
        offset: Qt.vector2d(0, 1)
        color: Qt.rgba(0, 0, 0, 0.45 * mark.color.a)
    }
    Rectangle {   // the mark
        id: mark
        readonly property real thick: 3 + 2 * Math.max(0, dock.noticed) * (1 - Math.max(0, Math.min(1, dock.spread)))
        readonly property real long: Theme.dockMark * Math.min(1, dock.squeeze * Theme.dockSlot / Theme.dockMarkSlot) + 1.5 * (thick - 3)
        readonly property rect at: app.box((Theme.dockEdge - thick) / 2 + dock.raised, long * Math.max(0, size.grown()), thick)
        x: at.x; y: at.y; width: at.width; height: at.height
        radius: thick / 2
        color: Qt.alpha(dock.ink, Math.max(0, strength.value))
        // While the app opens, it breathes: each time the spring arrives, it rests, then turns back.
        readonly property bool starting: Dock.isStarting(app.key)
        property bool beat: false
        onStartingChanged: beat = true
        Spring {
            id: strength
            target: mark.starting ? (mark.beat ? Theme.text.a : Theme.disabled.a)
                : app.focused ? Theme.text.a : app.windows.length > 0 ? Theme.disabled.a + 0.1 : dock.grown ? 0 : 0.18
            onRunningChanged: if (!running && mark.starting) breath.restart()
        }
        Timer { id: breath; interval: Theme.dockBreath; onTriggered: if (mark.starting) mark.beat = !mark.beat }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: app.index >= 0
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        property real from: 0
        property bool moved: false
        property int turned: 0

        onContainsMouseChanged: {
            if (containsMouse) dock.pointed = app.key;
            else if (dock.pointed === app.key) dock.pointed = "";
        }
        onPressed: e => {
            from = dock.on(mapToItem(dock.contentItem, e.x, e.y)) / dock.squeeze;
            moved = false;
            if (e.button === Qt.RightButton) dock.names.quiet();
        }
        onPositionChanged: e => {
            if (!(pressedButtons & Qt.LeftButton) || dock.menu.open || app.key === Dock.finder) return;   // that one keeps its place
            const now = dock.on(mapToItem(dock.contentItem, e.x, e.y)) / dock.squeeze;
            if (!moved && Math.abs(now - from) < 8) return;
            if (!moved) { moved = true; from -= spot.value; dock.dragged = app.key; }
            app.hand = Math.max(-dock.length / 2, Math.min(dock.length / 2, now - from));
            spot.follow(app.hand);
            dock.drag(app.key, app.hand);
        }
        onReleased: { drop(); if (!containsMouse) dock.names.asking = false; }
        onCanceled: { drop(); dock.names.asking = false; }
        function drop() {
            if (!app.held) return;
            spot.velocity = spot.speed();
            spot.value = app.hand;
            dock.dragged = "";
            spot.start();
            Dock.save();
        }
        onClicked: e => {
            if (moved) return;
            if (dock.menu.open) { dock.menu.open = false; return; }
            if (e.button !== Qt.RightButton) Cove.tap();
            const opens = e.button === Qt.MiddleButton || (e.button === Qt.LeftButton && app.windows.length === 0);
            if (opens) { knock.velocity = -Theme.dockKnock; knock.start(); }
            if (e.button === Qt.RightButton) dock.offer(app.key, dock.middle + app.first + app.length / 2);
            else if (app.key === Dock.finder) Launch.toggle(dock.screen.name);
            else if (e.button === Qt.LeftButton) Dock.press(app.key);
            else Dock.launch(app.key);
        }
        onWheel: e => {   // touchpads send many small steps
            turned += e.angleDelta.y;
            if (Math.abs(turned) < 120) return;
            Dock.cycle(app.key, turned > 0 ? -1 : 1);
            turned = 0;
        }
    }
}
