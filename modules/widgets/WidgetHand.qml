import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.common.options
import qs.common.state

// A widget dragged on the desktop itself, or its whole plate, by the rules of "Edit bar & widgets". What is held is drawn in a small
// window of its own over everything, moved with the pointer: a redraw down where the widgets are has Hyprland blur the wallpaper
// again, and a window as large as the screen has it draw all of it. The windows of the widgets stay as they are, without what was
// taken, until it is in its place; the one that was pressed has the pointer until then.
Scope {
    id: hand
    required property var desktop   // its WidgetDesktop
    readonly property var screen: desktop.modelData
    property bool busy: false       // from the lift until it is in its place
    property bool held: false
    property bool drawn: false      // it shows in the hand: gone from its plate
    property bool ready: false      // let go, the real one is drawn where it goes, unseen
    property bool placed: false     // and it is there: that one shows
    property string source: ""      // the window it came from
    property var list: []           // the widgets, with it out of its plate
    property string known: ""       // and as the file had them
    property var plate: null        // what is held
    property var others: []         // the other plates
    property var rest: []           // what stays of the plate it came from: { place, lines, members }
    property rect home              // where it goes when let go
    property point grab             // from its corner to the pointer
    property point at               // its corner, held
    property var landing: null
    property date now
    property var landed: []         // what was held, as the file has it now
    property bool lights: false     // pointed at, it is lit: held too, or it went dark and lit up again as it was let go
    property int hot: -1            // which of the plate
    property point pointer
    readonly property bool several: (plate?.members.length ?? 0) > 1

    // `widget`: the one under the pointer; `whole`: all of its plate. `from`: where the pointer was pressed, on the screen
    function lift(key, widget, whole, from, time, opens) {
        if (held) return false;
        const all = Widgets.shown(screen), index = all.findIndex(one => Widgets.same(one, widget));
        if (index < 0) return false;
        const before = Widgets.plates(all).find(plate => plate.members.some(m => m.index === index));
        known = JSON.stringify(Widgets.on(screen.name));
        list = whole ? all : Widgets.loosen(all, index);
        const plates = Widgets.plates(list), taken = plates.find(plate => plate.members.some(m => m.index === index));
        // The same one, before it was in its place: it is taken from where it is
        const looks = one => one.members.map(m => [m.widget.kind, m.widget.version, m.widget.size, m.widget.value, m.x, m.y].join()).join(" ");
        const again = busy && plate !== null && looks(plate) === looks(taken);
        const spot = Qt.point(goX.value, goY.value);
        if (busy && !again) leave();
        plate = taken;
        others = plates.filter(one => one !== plate);
        rest = others.filter(one => one.members.some(m => before.members.some(b => b.index === m.index)))
            .map(one => ({ place: Widgets.box(one, screen), lines: Widgets.lines(one), members: one.members.map(m => all[m.index]) }));
        home = Widgets.box(plate, screen);
        at = again ? spot : Qt.point(home.x, home.y);
        grab = Qt.point(from.x - at.x, from.y - at.y);
        lights = opens;
        hot = plate.members.findIndex(m => m.index === index);
        pointer = from;
        now = time;
        source = key;
        landing = null;
        if (!again) drawn = false;
        ready = false;
        placed = false;
        busy = true;
        held = true;
        goX.snap();
        goY.snap();
        return true;
    }
    function move(p) {   // it stays on its screen
        if (!held) return;
        pointer = p;
        at = Qt.point(Math.max(0, Math.min(screen.width - home.width, p.x - grab.x)), Math.max(0, Math.min(screen.height - home.height, p.y - grab.y)));
        landing = Widgets.landing([plate.columns, plate.rows], at, others, screen);
    }
    function drop() {
        if (!held) return;
        // Changed by something else meanwhile: that stays, and this goes back
        if (landing && known === JSON.stringify(Widgets.on(screen.name))) {
            home = landing.rect;
            const next = Widgets.landed(list, plate.members.map(m => m.index), landing);
            landed = plate.members.map(m => next[m.index]);
            Widgets.put(screen.name, next);
        }
        cancel();
        hot = plate.members.findIndex(m => over(Widgets.inside(m), home));
    }
    function cancel() {   // back to where it was
        if (!held) return;
        landing = null;
        held = false;
        goX.letGo();
        goY.letGo();
        Qt.callLater(desktop.settle);
    }
    function arrived() { if (busy && !held && ready && !goX.running && !goY.running) placed = true; }
    function settled() { ready = true; arrived(); }
    function leave() { busy = false; placed = false; ready = false; drawn = false; source = ""; landed = []; desktop.follow(); }
    function isHeld(widget) { return landed.some(one => Widgets.same(one, widget)); }
    function over(part, place) {   // the pointer, over a part of a plate
        const x = pointer.x - place.x - part.x, y = pointer.y - place.y - part.y;
        return x >= 0 && y >= 0 && x < part.width && y < part.height;
    }

    HandSpring { id: goX; moves: true; target: hand.held ? hand.at.x : hand.home.x; onTargetChanged: if (hand.held) carry(); onRunningChanged: if (!running) Qt.callLater(hand.arrived) }
    HandSpring { id: goY; moves: true; target: hand.held ? hand.at.y : hand.home.y; onTargetChanged: if (hand.held) carry(); onRunningChanged: if (!running) Qt.callLater(hand.arrived) }

    component Over: PanelWindow {
        screen: hand.screen
        anchors { top: true; left: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        property bool under: false   // two in one layer: no telling which is over the other
        WlrLayershell.layer: under ? WlrLayer.Top : WlrLayer.Overlay
        WlrLayershell.namespace: "sula-widget-hand"
    }
    readonly property color mark: Options.light ? Theme.dark : Theme.paperPopup   // as in Edit

    // Where it would go, under it: its place alone, or the plate it would make. As EditLanding
    LazyLoader {
        active: hand.busy
        Over {
            id: outline
            under: true
            readonly property var to: hand.landing && !hand.landing.union ? hand.landing.rect : null
            property rect last: hand.home
            onToChanged: if (to) {
                last = to;
                if (seen.value < 0.01) { toX.snap(); toY.snap(); }
            }
            Spring { id: toX; moves: true; target: outline.last.x }
            Spring { id: toY; moves: true; target: outline.last.y }
            Spring { id: seen; target: outline.to ? 1 : 0 }
            margins { left: Math.round(toX.value); top: Math.round(toY.value) }
            implicitWidth: hand.home.width
            implicitHeight: hand.home.height
            Rectangle {
                anchors.fill: parent
                radius: Theme.menuRadius
                color: Theme.highlight
                border { width: 1; color: Theme.dimmed }
                opacity: Math.max(0, Math.min(1, seen.value))
                visible: opacity > 0
            }
        }
    }
    LazyLoader {
        active: hand.busy && hand.others.length > 0
        Over {
            id: union
            under: true
            readonly property var to: hand.landing?.union ?? null
            property rect last
            // As large as the largest it could make: a window that changes size shows its old picture stretched meanwhile
            readonly property var boxes: hand.others.map(one => Widgets.box(one, hand.screen))
            implicitWidth: Math.min(hand.screen.width, Math.max(...boxes.map(p => p.width)) + Theme.widgetGap + hand.home.width)
            implicitHeight: Math.min(hand.screen.height, Math.max(...boxes.map(p => p.height)) + Theme.widgetGap + hand.home.height)
            margins { left: Math.round(last.x); top: Math.round(last.y) }
            onToChanged: if (to) {
                const from = hand.landing.beside;
                if (lit.value < 0.01) for (const [spring, at] of [[unionX, from.x], [unionY, from.y], [unionW, from.width], [unionH, from.height]]) {
                    spring.snap();
                    spring.value = at;
                }
                last = to;
                for (const spring of [unionX, unionY, unionW, unionH]) spring.start();
            }
            Spring { id: unionX; moves: true; target: union.last.x }
            Spring { id: unionY; moves: true; target: union.last.y }
            Spring { id: unionW; moves: true; target: union.last.width }
            Spring { id: unionH; moves: true; target: union.last.height }
            Spring { id: lit; target: union.to ? 1 : 0 }
            Rectangle {
                x: unionX.value - union.last.x
                y: unionY.value - union.last.y
                width: unionW.value
                height: unionH.value
                radius: Theme.menuRadius
                color: "transparent"
                border { width: 2; color: hand.mark }
                opacity: Math.max(0, Math.min(1, lit.value))
                visible: opacity > 0
            }
        }
    }
    LazyLoader {
        active: hand.busy
        Over {
            id: air
            readonly property int pad: glass.pad
            margins { left: Math.round(goX.value) - pad; top: Math.round(goY.value) - pad }
            implicitWidth: hand.home.width + 2 * pad
            implicitHeight: hand.home.height + 2 * pad
            Connections {   // the first may still be empty
                target: hand.drawn ? null : content.Window.window
                property int swaps: 0
                function onFrameSwapped() { if (++swaps > 1) hand.drawn = true; else content.Window.window.update(); }
            }
            Spring { id: up; moves: true; target: hand.held && hand.drawn ? 1 : 0 }
            QuickSpring { id: gone; quick: true; target: hand.placed ? 1 : 0; onValueChanged: if (value > 0.99 && hand.placed) Qt.callLater(() => { if (hand.placed) hand.leave(); }) }
            Item {
                id: content
                anchors.fill: parent
                scale: hand.several ? 1 : 1 + 0.03 * up.value
                opacity: Math.max(0, Math.min(1, 1 - gone.value))
                WidgetGlass {
                    id: glass
                    screen: hand.screen
                    place: Qt.rect(goX.value, goY.value, hand.home.width, hand.home.height)
                    lines: hand.plate ? Widgets.lines(hand.plate) : []
                }
                Repeater {
                    model: hand.plate?.members ?? []
                    Item {
                        id: one
                        required property var modelData
                        required property int index
                        readonly property rect spot: Widgets.inside(modelData)
                        x: air.pad + spot.x
                        y: air.pad + spot.y
                        width: spot.width
                        height: spot.height
                        WidgetFace { anchors.fill: parent; widget: one.modelData.widget; now: hand.now; covered: false; joined: hand.several }
                        WidgetLight { plate: hand.plate; part: one.modelData; on: hand.lights && hand.hot === one.index }
                    }
                }
            }
        }
    }
}
