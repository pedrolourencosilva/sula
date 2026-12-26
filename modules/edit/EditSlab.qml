import QtQuick
import qs.common
import qs.common.state
import qs.modules.widgets

// The plate of widgets that are joined, on the desktop being edited (EditDesktop), with the grip to move it whole. Apart, it draws
// back under those that stay and goes.
Item {
    id: slab
    required property var desk   // the EditDesktop it is on
    required property string modelData
    readonly property var known: desk.plates.find(plate => plate.group === modelData) ?? null
    property var plate: null   // the last known: apart, it draws back under who stays
    onKnownChanged: if (known) { plate = known; gone = []; }
    readonly property bool rides: desk.riding === modelData
    // Those taken out of it, for good: let go before it had drawn back, one counted again, and it grew over both
    property var gone: []
    readonly property string leaving: known ? ""
        : (plate?.keys ?? []).filter(key => !desk.seats[key] || desk.pieces[key]?.held || desk.pieces[key]?.turning).join(" ")
    onLeavingChanged: if (leaving !== "") gone = [...new Set([...gone, ...leaving.split(" ")])]
    readonly property var stay: (plate?.keys ?? []).filter(key => desk.seats[key] && !desk.pieces[key]?.held && !gone.includes(key))
    property rect goal
    readonly property rect wanted: {
        if (known) return Widgets.box(known, desk.screen);
        const all = stay.map(key => desk.seats[key].rect);
        if (!all.length) return goal;
        const x = Math.min(...all.map(p => p.x)), y = Math.min(...all.map(p => p.y));
        return Qt.rect(x, y, Math.max(...all.map(p => p.x + p.width)) - x, Math.max(...all.map(p => p.y + p.height)) - y);
    }
    onWantedChanged: goal = wanted
    Component.onCompleted: {
        plate = known;
        goal = wanted;
        const from = desk.seeds[modelData] ?? wanted;
        for (const [spring, at] of [[slabX, from.x], [slabY, from.y], [slabW, from.width], [slabH, from.height]]) {
            spring.snap();
            spring.value = at;
            spring.start();
        }
        lined.value = desk.seeds[modelData] ? 0 : 1;
        lined.start();
        delete desk.seeds[modelData];
    }
    onRidesChanged: if (!rides) { slabX.letGo(); slabY.letGo(); }
    HandSpring { id: slabX; moves: true; target: slab.rides ? desk.rideAt.x : slab.goal.x; onTargetChanged: if (slab.rides) carry() }
    HandSpring { id: slabY; moves: true; target: slab.rides ? desk.rideAt.y : slab.goal.y; onTargetChanged: if (slab.rides) carry() }
    Spring { id: slabW; moves: true; target: slab.goal.width }
    Spring { id: slabH; moves: true; target: slab.goal.height }
    Spring { id: lined; target: slab.known ? 1 : 0 }
    Spring { id: fading; target: slab.known ? slab.rides && desk.rideOut ? 0.4 : 0 : slab.stay.length ? 0 : 1 }
    readonly property bool done: known === null && ![slabX, slabY, slabW, slabH, fading].some(spring => spring.running)
    onDoneChanged: if (done) Qt.callLater(() => { if (slab?.done) desk.slabs = desk.slabs.filter(group => group !== slab.modelData); })

    parent: rides || lift.value > 0.01 ? desk.air : desk.ground
    Spring { id: lift; moves: true; target: slab.rides ? 1 : 0 }
    z: -1
    x: slabX.value
    y: slabY.value
    width: slabW.value
    height: slabH.value
    opacity: Math.max(0, 1 - fading.value)
    WidgetGlass {
        x: -pad
        y: -pad
        screen: desk.screen
        place: Qt.rect(slab.x, slab.y, slab.width, slab.height)
        lines: slab.plate ? Widgets.lines(slab.plate) : []
        lined: Math.max(0, Math.min(1, lined.value))
        shift: slab.rides ? Qt.point(0, 0) : Qt.point(slab.goal.x - slab.x, slab.goal.y - slab.y)
    }
    Rectangle {   // the grip, over the middle of its upper edge
        id: grip
        parent: desk.air
        z: 1
        width: 56
        height: 8
        radius: height / 2
        x: slab.x + (slab.width - width) / 2
        y: slab.y - height / 2
        scale: 1 / desk.size * (0.7 + 0.3 * shown.still(1))
        opacity: Math.max(0, Math.min(1, shown.value))
        visible: opacity > 0
        color: desk.mark
        readonly property bool wanted: desk.editing && slab.known !== null
            && (slab.rides || gripHand.containsMouse || desk.riding === "" && slab.known.keys.includes(desk.hovered))
        Spring { id: shown; target: grip.wanted ? 1 : 0 }
        MouseArea {
            id: gripHand
            property point grab
            anchors { fill: parent; margins: -10 }
            enabled: slab.known !== null
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: e => {
                const p = mapToItem(desk.desktop, e.x, e.y);
                Arrange.pile = "";
                grab = Qt.point(p.x - slab.x, p.y - slab.y);
                desk.rideAt = Qt.point(slab.x, slab.y);
                desk.riding = slab.modelData;
            }
            onPositionChanged: e => {
                if (!slab.rides) return;
                const p = mapToItem(desk.desktop, e.x, e.y);
                desk.rideAt = Qt.point(p.x - grab.x, p.y - grab.y);
                desk.rideOut = p.x < 0 || p.y < 0 || p.x > desk.desktop.width || p.y > desk.desktop.height;
                if (desk.rideOut) desk.landing = null;
                else desk.aim([slab.known.columns, slab.known.rows], desk.rideAt, slab.known.keys);
            }
            onReleased: drop()
            onCanceled: drop()
            function drop() {
                if (!slab.rides) return;
                const held = slab.known.keys, out = desk.rideOut;
                if (out) desk.remove(held);
                else if (desk.landing) desk.land(held);
                desk.riding = "";
                desk.rideOut = false;
            }
        }
    }
}
