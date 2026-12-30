import QtQuick
import qs.common
import qs.common.state
import qs.modules.widgets

// The plate of widgets that are joined, on the desktop being edited (EditDesktop). Held by its middle, it goes whole (EditPiece). Apart, it draws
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
}
