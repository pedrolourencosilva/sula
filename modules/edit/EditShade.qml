import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.common.options
import qs.common.state

// While the desktop is edited: a smaller one over the rest of the screen (EditDesktop), the modules taken out beside
// the bar, "Done", and what is being carried. Nothing exists otherwise.
Scope {
    id: host
    required property var screen
    required property var row          // the bar's BarModules
    readonly property bool editing: Arrange.screen === screen.name
    readonly property bool near: Arrange.near === screen.name   // made, unseen, before it is asked for
    readonly property string side: Place.barTo   // the one chosen, as in EditDesktop
    readonly property bool upright: Place.isUpright(side)
    readonly property bool stripped: editing && Arrange.barAway
    // The settings come back over the dark, which goes once they are there: with every frame of it the whole
    // screen is drawn again, and both at once lost half the frames (measured).
    property bool held: false
    Spring { id: shade; target: (host.editing || host.held) && (desk.item?.ready ?? false) ? 1 : 0 }
    readonly property real shown: Math.max(0, Math.min(1, shade.value))
    readonly property bool hides: (desk.item?.veil ?? 0) >= 1
    readonly property real veil: desk.item?.veil ?? 0
    // Told once it has arrived: every widget looks again at what covers it, and that fell on the first frames
    onShownChanged: if (shown === 1 && hides) Arrange.over = screen.name
    onHidesChanged: {
        if (hides) Arrange.veiled = screen.name;
        else if (Arrange.veiled === screen.name) Arrange.veiled = "";
        if (!hides && Arrange.over === screen.name) Arrange.over = "";
    }
    property real depth: host.upright ? 96 : 32   // of the lines of boxes, away from the bar
    readonly property real lead: 24   // from the bar to them, with the grip in its middle
    property real boxWidth: 96   // one for all, the widest name's: so the middle of two is the middle of the bar, where the grip is
    Spring { id: tools; target: host.editing && !host.stripped ? 1 : 0 }   // the boxes and "Done", which go at once
    readonly property real offered: Math.max(0, Math.min(1, tools.value))

    // What is drawn over the dark is light with every material, Light too.
    function light(like) { return Qt.alpha(Theme.paperPopup, like.a); }

    // The box of what is off: a dark one, much faded, and a dashed line.
    component Off: Item {
        id: off
        property bool lit: false
        height: 32
        // The dashes stretched a little, to go round a whole number of times: the last one lay over the first.
        readonly property real fit: {
            const around = Math.max(1, (2 * (width + height - 4) - (8 - 2 * Math.PI) * 9) / 1.2);
            return around / 7 / Math.max(1, Math.round(around / 7));
        }
        Rectangle {   // on its own: under the dashes, its edge showed between them
            anchors { fill: parent; margins: 1 }
            radius: 9
            color: Qt.alpha(Theme.darkPopup, Theme.editOutAlpha)
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: host.light(off.lit ? Theme.dimmed : Theme.disabled)
                strokeWidth: 1.2
                strokeStyle: ShapePath.DashLine
                capStyle: ShapePath.FlatCap   // square ones left a dot where the line starts
                dashPattern: [5 * off.fit, 2 * off.fit]
                fillColor: "transparent"
                PathRectangle { x: 1; y: 1; width: Math.max(0, off.width - 2); height: Math.max(0, off.height - 2); radius: 9 }
            }
        }
    }

    // Made a little at a time while it is only offered: at once, it stopped the menu it is offered in for 200 ms as that
    // opened (measured). Asked for before it is ready, the rest at once.
    onEditingChanged: if (editing) for (const part of [desk, offers, finish]) if (!part.item) part.active = true
    LazyLoader {
        id: desk
        activeAsync: host.near || host.editing || shade.value > 0
        PanelWindow {
            readonly property bool ready: desktop.ready
            readonly property real veil: desktop.veil
            screen: host.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore   // as large as the screen: the bar is over it
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "sula-shade"
            WlrLayershell.keyboardFocus: host.editing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region { item: host.editing ? desktop : null }
            Shortcut { sequence: "Escape"; onActivated: Arrange.back() }
            ClickGuard {}
            EditDesktop {
                id: desktop
                anchors.fill: parent
                screen: host.screen
                shown: host.shown
                editing: host.editing
                stripped: host.stripped
                band: host.lead + 14 + host.depth
            }
        }
    }

    // In small windows of their own: in the one of the dark, each of their frames was one of the whole screen.
    LazyLoader {
        id: offers
        activeAsync: host.near && (item !== null || (desk.item?.ready ?? false)) || host.editing || tools.value > 0   // one window at a time
        PanelWindow {
            screen: host.screen
            id: beds
            anchors { top: Place.bar !== "bottom"; bottom: Place.bar !== "top"; left: Place.bar !== "right"; right: Place.bar !== "left" }
            margins {   // from where the bar ends
                top: Place.bar === "top" ? Theme.barHeight : 0
                bottom: Place.bar === "bottom" ? Theme.barHeight : 0
                left: Place.bar === "left" ? Theme.barHeight : 0
                right: Place.bar === "right" ? Theme.barHeight : 0
            }
            readonly property real reach: host.lead + tray.edge + host.depth + tray.gap
            implicitWidth: Place.upright ? reach : 100   // the other one is of the screen
            implicitHeight: Place.upright ? 100 : reach
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-shade"
            WlrLayershell.keyboardFocus: host.editing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None   // a click on a box takes it
            Shortcut { sequence: "Escape"; onActivated: Arrange.back() }
            mask: Region { item: host.editing ? beside : null }
            MouseArea { id: beside; anchors.fill: parent; onClicked: Arrange.back() }
            BarGrip {
                upright: host.upright
                far: tray.away < 0
                edge: host.lead
                opacity: Math.max(0.0015, host.offered)
                toScreen: tray.toScreen
                screen: host.screen
            }
            ClickGuard {}
            Item {   // what is out of the bar, each on its own, in as many centred lines as it takes: beside the bar, the first the nearest to it
                id: tray
                readonly property real edge: 14
                readonly property int gap: 8
                // Its corner is at the edge of the bar, so that nothing moves as the window grows with the lines
                readonly property bool upright: host.upright
                readonly property int away: Place.isFar(host.side) ? -1 : 1
                readonly property real length: upright ? host.screen.height : host.screen.width
                readonly property real room: length - 2 * (upright ? Theme.widgetCell : edge)   // upright, off the piles, and as much at the other end: the middle is the bar's
                function corner(width, height) {
                    const far = away < 0 ? (upright ? width : height) - host.lead : host.lead;
                    return upright ? Qt.point(far, 0) : Qt.point(0, far);
                }
                readonly property point at: corner(beds.width, beds.height)
                readonly property real late: -20 * away * (1 - host.offered)
                x: at.x + (upright ? late : 0)
                y: at.y + (upright ? 0 : late)
                // And on the screen, for what lands on a box
                readonly property point onScreen: {
                    const bar = Theme.barHeight;
                    const p = corner(host.screen.width - (host.upright ? bar : 0), host.screen.height - (host.upright ? 0 : bar));
                    return Qt.point(p.x + (host.side === "left" ? bar : 0), p.y + (host.side === "top" ? bar : 0));
                }
                function toScreen(p) {   // from a point of this window
                    return Qt.point(p.x - at.x + onScreen.x, p.y - at.y + onScreen.y);
                }
                function longOf(box) { return upright ? box.height : box.width; }
                opacity: Math.max(0.0015, host.offered)   // as EditDesktop: drawn before it is asked for
                property int made: 0   // the boxes that exist, for `places` to look again
                function split(shown, room) {
                    const lines = [];
                    for (const box of shown) {
                        let line = lines[lines.length - 1];
                        if (!line || line.width + gap + longOf(box) > room) lines.push(line = { width: -gap, boxes: [] });
                        line.boxes.push(box);
                        line.width += gap + longOf(box);
                    }
                    return lines;
                }
                readonly property real widest: {
                    let most = 0;
                    for (let i = 0; i < made; i++) {
                        const box = boxes.itemAt(i);
                        if (box && Arrange.usable(box.modelData)) most = Math.max(most, box.asked);
                    }
                    return most;
                }
                onWidestChanged: if (widest > 0) host.boxWidth = widest
                readonly property bool sized: room > 0   // the window has no size yet: placed now, they slid in from half a screen away
                readonly property real depth: laid.depth
                readonly property var places: laid.places
                onDepthChanged: if (depth > 0) host.depth = depth
                readonly property var laid: {   // by key: the corner of its box; and how far from the bar they go
                    const shown = [], places = {};
                    if (!sized) return { places, depth: 0 };
                    for (let i = 0; i < made; i++) if (boxes.itemAt(i)?.here) shown.push(boxes.itemAt(i));
                    let lines = split(shown, room);
                    // More than one: as even as they go, not a full one and what is left
                    const count = lines.length, all = lines.reduce((sum, line) => sum + line.width, 0);
                    if (count > 1)
                        for (let width = all / count; width < room; width += gap) {
                            const even = split(shown, width);
                            if (even.length === count) { lines = even; break; }
                        }
                    let from = 0;
                    for (const line of lines) {
                        let along = Math.round((length - line.width) / 2);
                        for (const box of line.boxes) {
                            const across = away * from - (away < 0 ? (upright ? box.width : box.height) : 0);
                            places[box.modelData] = upright ? Qt.point(across, along) : Qt.point(along, across);
                            along += longOf(box) + gap;
                        }
                        from += gap + (upright ? Math.max(...line.boxes.map(box => box.width)) : line.boxes[0].height);
                    }
                    return { places, depth: Math.max(0, from - gap) };
                }
                Off {   // where to drop the one held, with none there to show it; the mark stays in the bar
                    id: spot
                    x: tray.upright ? (tray.away < 0 ? -width : 0) : (tray.length - width) / 2
                    y: tray.upright ? (tray.length - height) / 2 : tray.away < 0 ? -height : 0
                    readonly property string key: Arrange.held
                    width: host.boxWidth
                    opacity: Math.max(0, Math.min(1, offer.value))
                    visible: opacity > 0
                    Spring {
                        id: offer
                        target: spot.key !== "" && spot.key !== "mark"
                            && !Arrange.layout.removed.some(key => key !== spot.key && Arrange.usable(key)) ? 1 : 0
                    }
                }
                Repeater {
                    id: boxes
                    model: Arrange.keys
                    onItemAdded: tray.made++
                    onItemRemoved: tray.made--
                    Off {
                        id: chip
                        required property string modelData
                        readonly property bool out: Arrange.layout.removed.includes(modelData) && Arrange.usable(modelData)
                        readonly property bool here: out || chipMouse.pressed   // pressed, it keeps the pointer
                        visible: here
                        opacity: out && Arrange.ghost !== modelData ? 1 : 0
                        readonly property real asked: Math.ceil(name.implicitWidth) + 28
                        width: host.boxWidth
                        lit: chipMouse.containsMouse || Arrange.lit === modelData
                        // The boxes move at once; one already there slides instead.
                        readonly property var place: tray.places[modelData] ?? null
                        property var before: null
                        onPlaceChanged: {
                            if (!place) { before = null; return; }
                            if (before && before.x === place.x && before.y === place.y) return;
                            if (before && opacity > 0) {
                                slideX.go(before.x - place.x);
                                slideY.go(before.y - place.y);
                            } else { slideX.snap(); slideY.snap(); }
                            before = place;
                            x = place.x;
                            y = place.y;
                            // Where it is (without the slide), for what lands on it
                            Arrange.slots = Object.assign({}, Arrange.slots, { [modelData]:
                                Qt.point(x + width / 2 + tray.onScreen.x, y + height / 2 + tray.onScreen.y) });
                        }
                        component Slide: Spring {
                            moves: true
                            function go(by) { if (by === 0) return; value += by; span = Math.abs(value); start(); }
                        }
                        Slide { id: slideX }
                        Slide { id: slideY }
                        transform: Translate { x: slideX.value; y: slideY.value }
                        Label {
                            id: name
                            anchors.centerIn: parent
                            text: Arrange.names[chip.modelData]
                            color: host.light(BarTone.lit(lit.value))
                            QuickSpring { id: lit; quick: true; target: chip.lit ? 1 : 0 }
                        }
                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.OpenHandCursor
                            onPositionChanged: e => {
                                if (!pressed) return;
                                const at = tray.toScreen(mapToItem(null, e.x, e.y));
                                if (Arrange.held !== chip.modelData) {
                                    const c = tray.toScreen(chip.mapToItem(null, chip.width / 2, chip.height / 2));
                                    if (!(chip.modelData in Arrange.shots))   // until its picture comes, the real one stays unseen
                                        Arrange.shots = Object.assign({}, Arrange.shots, { [chip.modelData]: null });
                                    Arrange.lift(chip.modelData, c, at);
                                }
                                host.row.carry(chip.modelData, at);
                            }
                            onReleased: Arrange.release()
                            onCanceled: Arrange.release()
                        }
                    }
                }
            }
        }
    }
    LazyLoader {
        id: finish
        activeAsync: host.near && offers.item !== null || host.editing || tools.value > 0
        PanelWindow {
            screen: host.screen
            // In line with the piles, which have the middle, and in the corner where no menu of the bar comes
            readonly property bool high: Place.bar === "bottom"
            readonly property bool left: Place.bar === "right"
            readonly property real level: (Theme.widgetCell - implicitHeight) / 2
            readonly property real side: 2 * Theme.widgetGap - 10
            anchors { bottom: !high; top: high; right: !left; left: left }
            margins { bottom: high ? 0 : level; top: high ? level : 0; right: left ? 0 : side; left: left ? side : 0 }
            implicitWidth: Theme.editDoneWidth + 20
            implicitHeight: Theme.editDoneHeight + 20
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-shade"
            mask: Region { item: host.editing ? button : null }
            ClickGuard {}
            Rectangle {
                id: button
                anchors.horizontalCenter: parent.horizontalCenter
                y: 10
                width: Theme.editDoneWidth
                height: Theme.editDoneHeight
                radius: height / 2
                color: host.light(Theme.text)
                opacity: Math.max(0.0015, (over.containsMouse ? 0.88 : 1) * host.offered * press.shade)
                scale: 1 - (1 - Theme.pressScale) * 0.4 * press.still(0)
                PressSpring { id: press; held: over.pressed }
                Label { anchors.centerIn: parent; text: "Done"; color: Theme.dark; font.pixelSize: Theme.largeFontSize; font.weight: Theme.strongWeight }
                MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: Arrange.stop() }
            }
        }
    }

    // What is carried is one object from the press to where it rests, drawn over bar and screen.
    LazyLoader {
        active: host.editing && Arrange.ghost !== ""
        PanelWindow {
            screen: host.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-ghost"
            mask: Region {}
            Rectangle {
                id: ghost
                readonly property string key: Arrange.ghost
                readonly property var shot: Arrange.shots[key] ?? null
                readonly property bool held: Arrange.held === key
                onHeldChanged: if (!held) { cx.letGo(); cy.letGo(); }
                readonly property bool out: Arrange.layout.removed.includes(key)
                readonly property bool below: held ? host.row.away(Arrange.pointer) >= Theme.barHeight + 8 : out
                readonly property real inBar: Math.max(28, (host.row.sizes[key] || host.row.full[key] || 60) - host.row.leadOf(key))
                readonly property real asBox: host.boxWidth
                readonly property point home: {   // where it goes when let go
                    if (out) return Arrange.slots[key] ?? Arrange.pointer;
                    const at = Place.box(Place.bar, (host.row.positions[key] ?? 0) + host.row.leadOf(key) + inBar / 2, Theme.barHeight / 2, 0, 0, host.screen.width, host.screen.height);
                    return Qt.point(at.x, at.y + 2 * plate.value);
                }
                readonly property point to: held ? Qt.point(Arrange.pointer.x + Arrange.grab.x, Arrange.pointer.y + Arrange.grab.y) : home
                HandSpring { id: cx; moves: true; target: ghost.to.x; onTargetChanged: if (ghost.held) carry() }
                HandSpring { id: cy; moves: true; target: ghost.to.y; onTargetChanged: if (ghost.held) carry() }
                Spring { id: morph; moves: true; target: ghost.below ? 1 : 0 }
                Spring { id: up; moves: true; target: ghost.held ? 1 : 0; Component.onCompleted: { value = 0; start(); } }
                // Landing in the bar, the plate goes as the piece has it there: gone, unless the pointer is on it.
                Spring { id: plate; target: ghost.held || Arrange.hovered === ghost.key ? 1 : 0; Component.onCompleted: snap() }
                readonly property real plated: Math.max(0, Math.min(1, plate.value))
                // No room: the shake and the red of a refused password.
                Spring { id: shake; target: 0; stiffness: Theme.shakeStiffness; damping: Theme.shakeDamping }
                RefusedGlow { id: glow; z: 1 }
                Connections {
                    target: Arrange
                    function onRefusal() { shake.velocity = -Theme.shakeSpeed; shake.start(); glow.flash(); }
                }
                Timer {   // settled: the real one takes over
                    running: !ghost.held && !shake.running && !cx.running && !cy.running && !morph.running && !up.running && !plate.running
                    interval: 30
                    onTriggered: Arrange.ghost = ""
                }
                x: cx.value - width / 2 + shake.value
                y: cy.value - height / 2
                readonly property real wide: host.upright ? 24 : inBar
                readonly property real tall: host.upright ? inBar : 24
                width: wide + (asBox - wide) * morph.value
                height: tall + (32 - tall) * morph.value
                radius: 7 + 2 * morph.value
                scale: 1 + 0.06 * up.value
                // From the plate of a piece of the bar to the faded, dashed box of what is off.
                readonly property real gone: Math.max(0, Math.min(1, morph.value))
                color: Qt.alpha(host.row.plate, host.row.plate.a * plated * (1 - gone))
                RectangularShadow {
                    z: -1
                    anchors.fill: parent
                    radius: parent.radius
                    blur: 16
                    offset.y: 4
                    color: Qt.alpha("black", Theme.shadowStrength)
                    opacity: Math.max(0, Math.min(1, up.value))
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border { width: 1; color: Theme.outline }
                    opacity: ghost.plated * (1 - ghost.gone)
                }
                Off { anchors.fill: parent; opacity: ghost.gone }
                Image {
                    anchors.centerIn: parent
                    width: !ghost.shot ? 0 : host.upright ? Theme.barHeight : ghost.inBar
                    height: host.upright ? ghost.inBar : Theme.barHeight
                    fillMode: Image.PreserveAspectFit
                    source: ghost.shot?.url ?? ""
                    opacity: 1 - ghost.gone
                }
                Label {
                    id: name
                    anchors.centerIn: parent
                    text: Arrange.names[ghost.key] ?? ""
                    color: host.light(Theme.text)
                    opacity: ghost.shot ? ghost.gone : 1
                }
            }
        }
    }
}
