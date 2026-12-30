import QtQuick
import Quickshell
import qs.common
import qs.services
import "../../services/displayGeometry.js" as Geometry

// The screens as they stand, to scale. A click picks one, and the outline slides to it. Dragging
// moves it: it goes against the nearest side of another, never over one, and an outline shows where
// it will land. A screen that is off, or that mirrors another, waits at the right.
Item {
    id: map
    property string picked: Screen.name   // a connector: the one the settings are on
    readonly property var outputs: Displays.outputs
    readonly property var output: outputs.find(o => o.connector === picked) ?? outputs[0] ?? null
    width: parent?.width ?? 0
    height: tall.value   // as high as the screens stand
    readonly property int most: 146
    MenuSpring { id: tall; moves: true; target: map.most }

    function stands(o) { return o.enabled && !o.mirrorOf; }
    function nameOf(o) {
        return o.internal ? "Laptop" : Quickshell.screens.find(s => s.name === o.connector)?.model || o.name;
    }
    function sizeOf(o) {   // as it is placed: after its scale and its rotation
        const g = o.geometry ?? {}, scale = g.scale || 1, turned = g.transform % 2;
        const w = (g.width || o.resolutions[0]?.width || 1920) / scale;
        const h = (g.height || o.resolutions[0]?.height || 1080) / scale;
        return { width: turned ? h : w, height: turned ? w : h };
    }

    // Every screen's box, in the compositor's pixels.
    readonly property var boxes: {
        const all = outputs.filter(stands).map(o => Object.assign(
            { id: o.id, x: pending?.[o.id]?.x ?? o.geometry.x, y: pending?.[o.id]?.y ?? o.geometry.y }, sizeOf(o)));
        let right = all.length ? Math.max(...all.map(b => b.x + b.width)) : 0;
        const top = all.length ? Math.min(...all.map(b => b.y)) : 0;
        for (const o of outputs.filter(o => !stands(o))) {
            const box = Object.assign({ id: o.id, x: right + 400, y: top, aside: true }, sizeOf(o));
            right = box.x + box.width;
            all.push(box);
        }
        return all;
    }
    function boxOf(id) { return boxes.find(b => b.id === id); }

    // The scale and the middle stand still while something is held.
    property string held: ""
    property var landing: null   // where all would go
    property var pending: null   // where they were sent, until the compositor has them
    property bool placed: false
    property real k: 0.04
    property point zero: Qt.point(0, 0)
    function fit() {
        if (held !== "" || !boxes.length) return;
        const x1 = Math.min(...boxes.map(b => b.x)), x2 = Math.max(...boxes.map(b => b.x + b.width));
        const y1 = Math.min(...boxes.map(b => b.y)), y2 = Math.max(...boxes.map(b => b.y + b.height));
        k = Math.min(0.06, (width - 80) / (x2 - x1), most / (y2 - y1));
        const first = !placed, high = Math.ceil((y2 - y1) * k);
        placed = true;
        tall.target = high;
        if (first) tall.snap();
        zero = Qt.point((width - (x2 - x1) * k) / 2 - x1 * k, (high - (y2 - y1) * k) / 2 - y1 * k);
    }
    onBoxesChanged: fit()
    onWidthChanged: fit()
    Component.onCompleted: fit()
    Connections {
        target: Displays
        function onLayoutBusyChanged() { if (!Displays.layoutBusy) map.pending = null; }
    }

    function drop() {
        const to = landing;
        held = "";
        landing = null;
        if (to) {
            const rows = Displays.snapshot();
            for (const row of rows) {
                const rect = to.find(r => r.id === row.id);
                if (rect) { row.x = rect.x; row.y = rect.y; }
            }
            const places = {};
            to.forEach(r => places[r.id] = r);
            pending = places;
            if (!Displays.applyLayout(rows, Displays.revision) || !Displays.layoutBusy) pending = null;
        }
        fit();
    }

    Rectangle {   // where it will land
        id: shadow
        readonly property var box: map.held !== "" ? map.boxOf(map.held) : null
        readonly property var rect: map.landing?.find(r => r.id === map.held) ?? null
        visible: opacity > 0.01
        opacity: show.value
        x: gx.value
        y: gy.value
        radius: Theme.menuRadius
        color: Qt.alpha(Theme.text, 0.05)
        border { width: 1; color: Theme.dimmed }
        onBoxChanged: if (box) { width = box.width * map.k; height = box.height * map.k; gx.snap(); gy.snap(); }
        Spring { id: show; target: shadow.rect ? 1 : 0 }
        Spring { id: gx; moves: true; target: shadow.rect ? map.zero.x + shadow.rect.x * map.k : gx.value }
        Spring { id: gy; moves: true; target: shadow.rect ? map.zero.y + shadow.rect.y * map.k : gy.value }
    }

    // Where the landing place is level with another screen (tops, middles, bottoms, or the sides),
    // a line says so.
    readonly property var guides: {
        const found = [null, null, null];
        const d = landing?.find(r => r.id === held);
        if (!d) return found;
        const rest = landing.filter(r => r !== d);
        // At the left or right of one of them: the line lies flat. Above or below: it stands.
        const beside = rest.some(o => (d.x + d.width === o.x || d.x === o.x + o.width) && d.y < o.y + o.height && o.y < d.y + d.height);
        for (const o of rest) {
            const a = beside ? d.y : d.x, len = beside ? d.height : d.width;
            const b = beside ? o.y : o.x, other = beside ? o.height : o.width;
            const from = Math.min(beside ? d.x : d.y, beside ? o.x : o.y);
            const to = Math.max(beside ? d.x + d.width : d.y + d.height, beside ? o.x + o.width : o.y + o.height);
            [[a, b], [a + len / 2, b + other / 2], [a + len, b + other]].forEach((pair, n) => {
                if (Math.abs(pair[0] - pair[1]) <= 1) found[n] = { flat: beside, at: pair[1], from: from, to: to };
            });
        }
        return found;
    }
    Repeater {
        model: 3
        Rectangle {
            id: guide
            required property int index
            property var seen: null   // kept while it fades
            readonly property var line: map.guides[index]
            onLineChanged: if (line) seen = line
            z: 2
            visible: opacity > 0.01
            opacity: shown.value
            color: Theme.text
            x: !seen ? 0 : map.zero.x + (seen.flat ? seen.from : seen.at) * map.k - (seen.flat ? 10 : 0)
            y: !seen ? 0 : map.zero.y + (seen.flat ? seen.at : seen.from) * map.k - (seen.flat ? 0 : 10)
            width: !seen ? 0 : seen.flat ? (seen.to - seen.from) * map.k + 20 : 1
            height: !seen ? 0 : seen.flat ? 1 : (seen.to - seen.from) * map.k + 20
            Spring { id: shown; target: guide.line ? 1 : 0 }
        }
    }

    Repeater {
        model: ScriptModel { values: map.outputs.map(o => o.id) }   // keeps them while they move
        Rectangle {
            id: monitor
            required property string modelData
            readonly property var out: map.outputs.find(o => o.id === modelData) ?? null
            readonly property var box: map.boxOf(modelData) ?? null
            readonly property bool held: map.held === modelData
            property bool picked: false   // for the arrows (MenuKeys): they choose it, the pointer also moves it
            readonly property bool takesKeys: true
            function press() { if (out) { Cove.tap(); map.picked = out.connector; } }
            PickRing { on: monitor.picked }
            onHeldChanged: if (!held) { px.letGo(); py.letGo(); }
            property point at: Qt.point(0, 0)   // while held, under the pointer
            x: px.value + 1
            y: py.value + 1
            width: sw.value - 2
            height: sh.value - 2
            z: held ? 1 : 0
            radius: Theme.menuRadius
            color: Qt.tint(Theme.lightGlass ? Theme.paperPopup : Theme.dark, Qt.alpha(Theme.text, ground.value))
            QuickSpring { id: ground; quick: true; target: monitor.held ? 0.16 : area.containsMouse || monitor.picked ? 0.11 : 0.07 }
            opacity: box?.aside ? Theme.disabled.a : 1
            scale: 1 + 0.04 * lift.value
            Spring { id: lift; moves: true; target: monitor.held ? 1 : 0 }
            HandSpring { id: px; moves: true; target: monitor.held ? monitor.at.x : map.zero.x + (monitor.box?.x ?? 0) * map.k; onTargetChanged: if (monitor.held) carry() }
            HandSpring { id: py; moves: true; target: monitor.held ? monitor.at.y : map.zero.y + (monitor.box?.y ?? 0) * map.k; onTargetChanged: if (monitor.held) carry() }
            Spring { id: sw; moves: true; target: (monitor.box?.width ?? 0) * map.k }
            Spring { id: sh; moves: true; target: (monitor.box?.height ?? 0) * map.k }
            Column {
                anchors.centerIn: parent
                width: parent.width - 8
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; font.weight: Theme.strongWeight; text: monitor.out ? map.nameOf(monitor.out) : "" }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    color: Theme.dimmed
                    text: !monitor.out ? "" : !monitor.out.enabled ? "Off" : monitor.out.mirrorOf ? "Mirroring" : monitor.out.connector
                }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true   // the page does not scroll with it
                property point from
                readonly property bool movable: !!monitor.box && !monitor.box.aside && map.boxes.filter(b => !b.aside).length > 1
                cursorShape: !movable ? Qt.ArrowCursor : monitor.held ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: mouse => from = mapToItem(map, mouse.x, mouse.y)
                onPositionChanged: mouse => {
                    if (!pressed || !movable || Displays.busy || Displays.layoutBusy) return;
                    const p = mapToItem(map, mouse.x, mouse.y);
                    const dx = p.x - from.x, dy = p.y - from.y;
                    if (!monitor.held && Math.hypot(dx, dy) < 6) return;
                    monitor.at = Qt.point(map.zero.x + monitor.box.x * map.k + dx, map.zero.y + monitor.box.y * map.k + dy);
                    map.held = monitor.modelData;
                    map.landing = Displays.arrangement(monitor.modelData, monitor.box.x + dx / map.k,
                                                       monitor.box.y + dy / map.k, 4 / map.k);
                }
                onReleased: {
                    if (monitor.held) map.drop();
                    else monitor.press();
                }
                onCanceled: map.drop()
            }
        }
    }
    Rectangle {   // the one picked
        id: chosen
        readonly property var box: map.output && map.held === "" ? map.boxOf(map.output.id) : null
        property var seen: null
        onBoxChanged: if (box) seen = box
        visible: opacity > 0.01
        opacity: ring.value
        x: rx.value
        y: ry.value
        width: rw.value
        height: rh.value
        radius: Theme.menuRadius
        color: "transparent"
        border { width: 2; color: Theme.text }
        Spring { id: ring; target: map.held === "" ? 1 : 0 }
        Spring { id: rx; moves: true; target: chosen.seen ? map.zero.x + chosen.seen.x * map.k + 1 : 0 }
        Spring { id: ry; moves: true; target: chosen.seen ? map.zero.y + chosen.seen.y * map.k + 1 : 0 }
        Spring { id: rw; moves: true; target: chosen.seen ? chosen.seen.width * map.k - 2 : 0 }
        Spring { id: rh; moves: true; target: chosen.seen ? chosen.seen.height * map.k - 2 : 0 }
    }
}
