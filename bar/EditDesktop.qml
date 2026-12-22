import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.common

// The desktop while it is edited: the wallpaper with the widgets, smaller, to make room for what goes in
// the bar and on it. The real ones are behind the windows, so these are others, drawn alike.
// A widget is dragged to another place, or out of the desktop to take it away; or its cross does. New ones
// are dragged from the piles under it (WidgetPiles). Let go against another, they join in one plate; pulled
// out of it, one is alone again; by its grip, a plate goes whole.
Item {
    id: edit
    required property var screen
    required property real shown      // 0 as it is, 1 edited
    required property real band       // what the boxes under the bar take
    required property bool editing
    readonly property bool ready: paper.status !== Image.Loading || late

    property bool late: false         // the picture takes too long: it goes without
    Timer { running: true; interval: 500; onTriggered: edit.late = true }

    // First it covers the windows, then it goes: the real desktop shows through only while both are nearly the same.
    readonly property real veil: Math.min(1, shown / 0.25)
    readonly property real gone: Math.max(0, (shown - 0.1) / 0.9)
    opacity: veil

    readonly property color mark: Options.light ? Theme.dark : Theme.paperPopup   // what is drawn over the plates
    readonly property int below: Theme.widgetCell   // kept free under it
    Spring { id: top; target: edit.band }
    readonly property real fit: Math.min(Theme.editDesktop, (height - top.value - below) / screen.height)
    readonly property real size: 1 - (1 - fit) * gone

    Loader { id: covers; anchors.fill: parent; source: "EditCovers.qml"; onLoaded: item.active = Qt.binding(() => edit.veil >= 1) }   // not there without the native module
    EditBackdrop { anchors.fill: parent; screen: edit.screen; down: Theme.barHeight }
    MouseArea { anchors.fill: parent; onClicked: Arrange.back() }

    // --- the widgets ---
    // Each with a key of its own while this lasts, so that taking one away changes no other.
    property var widgets: ({})
    property var keys: []
    Component.onCompleted: {
        const found = {};
        Widgets.on(screen.name).forEach((widget, i) => found[i] = widget);
        widgets = found;
        keys = Object.keys(found);
    }
    function save() { Widgets.put(screen.name, keys.filter(key => key !== fresh).map(key => widgets[key]).filter(Boolean)); }
    function remove(gone) {   // keys, from the file; their plates go on until they are gone
        gone.forEach(detach);
        const left = Object.assign({}, widgets);
        gone.forEach(key => delete left[key]);
        widgets = left;
        save();
    }
    // --- the plates they make ---
    property var plates: {
        const known = keys.filter(key => key !== fresh && widgets[key]);
        return Widgets.plates(known.map(key => widgets[key])).map(plate => Object.assign(plate, { keys: plate.members.map(m => known[m.index]) }));
    }
    readonly property var seats: {   // by key: its plate, and where it is on the desktop
        const found = {};
        for (const plate of plates) {
            const p = Widgets.box(plate, screen);
            plate.members.forEach((m, i) => {
                const q = Widgets.inside(m);
                found[plate.keys[i]] = { plate, inside: q, rect: Qt.rect(p.x + q.x, p.y + q.y, q.width, q.height) };
            });
        }
        return found;
    }
    property var slabs: []      // the groups with a common plate drawn
    property var seeds: ({})    // where each starts from
    onPlatesChanged: {
        const added = plates.filter(plate => plate.group && !slabs.includes(plate.group)).map(plate => plate.group);
        if (added.length) slabs = [...slabs, ...added];
    }
    function detach(key) {   // out of its plate
        const known = keys.filter(other => other !== fresh && widgets[other]), index = known.indexOf(key);
        if (index < 0 || !widgets[key].group) return;
        const next = {};
        Widgets.loosen(known.map(other => widgets[other]), index).forEach((widget, i) => next[known[i]] = widget);
        widgets = Object.assign({}, widgets, next);
    }

    // Where what is held goes when let go: joined to a plate, or alone in the nearest free place
    property var landing: null
    function aim(cells, at, skip) {
        const others = plates.filter(plate => !plate.keys.some(key => skip.includes(key)));
        const joint = Widgets.joint(cells, at, others, screen);
        const to = joint ?? Widgets.nearest(cells, at, others.map(plate => Widgets.box(plate, screen)), screen);
        if (!to) { landing = null; return; }
        const rect = Widgets.box(Object.assign({ columns: cells[0], rows: cells[1] }, to), screen);
        let line = null;
        if (joint) {
            const p = Widgets.box(joint.plate, screen), gap = Theme.widgetGap, thick = gap / 4;
            const across = p.y === rect.y && p.height === rect.height;   // side by side
            line = across ? Qt.rect(Math.max(p.x, rect.x) - (gap + thick) / 2, p.y + gap, thick, p.height - 2 * gap)
                          : Qt.rect(p.x + gap, Math.max(p.y, rect.y) - (gap + thick) / 2, p.width - 2 * gap, thick);
        }
        landing = Object.assign({ rect, line }, to);
    }
    function land(held) {   // the keys held: one, or a whole plate
        const to = landing, next = Object.assign({}, widgets);
        const mine = held.length > 1 ? plates.find(plate => plate.keys.includes(held[0])) : Widgets.whole([next[held[0]]], [0]);
        const order = held.length > 1 ? mine.keys : held;
        Widgets.seat(mine, to).forEach((spot, i) => next[order[i]] = Object.assign({}, next[order[i]], spot));
        if (to.plate) {
            let group = to.plate.group || mine.group;
            if (!group) {
                group = Widgets.newGroup([...Object.values(next), ...slabs.map(group => ({ group }))]);
                seeds[group] = Widgets.box(to.plate, screen);
            }
            [...to.plate.keys, ...order].forEach(key => next[key] = Object.assign({}, next[key], { group }));
        }
        landing = null;
        if (held.includes(fresh)) fresh = "";
        widgets = next;
        save();
    }

    // --- a whole plate, held by its grip ---
    property string riding: ""   // its group
    property string hovered: ""  // the widget under the pointer
    property point rideAt        // its corner
    property bool rideOut: false

    // --- a new one, on its way from a pile ---
    property string fresh: ""   // its key, until it has a place
    property int made: 0
    property rect from          // where it was on the pile, on the desktop
    property var pieces: ({})   // by key, for the pile to move
    function begin(look, mini, part) {   // `mini` is the small plate held; `part`, where on it
        from = mini.mapToItem(desktop, 0, 0, mini.width, mini.height);
        fresh = "new" + made++;
        widgets = Object.assign({}, widgets, { [fresh]: Object.assign({}, look, { corner: "top-left", column: 0, row: 0 }) });
        keys = [...keys, fresh];
        pieces[fresh]?.lift(part);
    }
    function carry(p) { pieces[fresh]?.carry(piles.mapToItem(desktop, p.x, p.y)); }
    function drop(home) {   // `home`: the pile, where it goes back to when let go outside
        const p = home.mapToItem(desktop, 0, 0, home.width, home.height);
        from = p;
        pieces[fresh]?.drop();
    }
    function forget(key) {   // back in its pile
        if (fresh === key) fresh = "";
        const left = Object.assign({}, widgets);
        delete left[key];
        widgets = left;
        keys = keys.filter(other => other !== key);
    }
    SystemClock { id: time; precision: SystemClock.Minutes }

    Item {
        id: desktop
        width: edit.screen.width
        height: edit.screen.height
        transformOrigin: Item.TopLeft
        scale: edit.size
        x: width * (1 - edit.size) / 2
        y: (top.value + (edit.height - top.value - edit.below - edit.fit * height) / 2) * edit.gone - Theme.barHeight * (1 - edit.gone)

        RectangularShadow {
            anchors.fill: parent
            radius: view.radius
            blur: Theme.shadowReach
            offset.y: Theme.shadowDrop
            color: Qt.alpha("black", Theme.shadowStrength)
        }
        ClippingRectangle {
            id: view
            anchors.fill: parent
            radius: Theme.menuRadius / edit.size * edit.gone
            color: Theme.darkPopup
            Image {
                id: paper
                anchors.fill: parent
                source: GlassPaper.address(WallpaperFile.pathFor(edit.screen.name))
                // As sharp as it ends: it is only larger while it comes and goes
                sourceSize: Qt.size(Math.ceil(width * Theme.editDesktop * Screen.devicePixelRatio), Math.ceil(height * Theme.editDesktop * Screen.devicePixelRatio))
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        MouseArea { anchors.fill: parent; onClicked: Arrange.pile = "" }   // only outside it leaves

        Rectangle {   // where what is held would go, alone
            id: outline
            readonly property var to: edit.landing && !edit.landing.line ? edit.landing.rect : null
            property rect last
            onToChanged: if (to) {
                last = to;
                if (seen.value < 0.01) { goX.snap(); goY.snap(); }
            }
            Spring { id: goX; target: outline.last.x }
            Spring { id: goY; target: outline.last.y }
            Spring { id: seen; target: outline.to ? 1 : 0 }
            x: goX.value
            y: goY.value
            width: last.width
            height: last.height
            radius: Theme.menuRadius
            color: Theme.highlight
            border { width: 1 / edit.size; color: Theme.dimmed }
            opacity: seen.value
            visible: opacity > 0
        }
        Rectangle {   // the edge where it would join
            id: seam
            readonly property var to: edit.landing?.line ?? null
            property rect last
            onToChanged: if (to) last = to
            Spring { id: lit; target: seam.to ? 1 : 0 }
            parent: air
            z: 2
            x: last.x
            y: last.y
            width: last.width
            height: last.height
            radius: Math.min(width, height) / 2
            color: edit.mark
            scale: 0.7 + 0.3 * lit.value
            opacity: Math.max(0, Math.min(1, lit.value))
            visible: opacity > 0
        }

        Item {
            id: ground
            anchors.fill: parent
            Repeater {   // the plates of those joined, under them
                model: ScriptModel { values: edit.slabs }
                Item {
                    id: slab
                    required property string modelData
                    readonly property var known: edit.plates.find(plate => plate.group === modelData) ?? null
                    property var plate: null   // the last known: apart, it draws back under who stays
                    onKnownChanged: if (known) plate = known
                    readonly property bool rides: edit.riding === modelData
                    readonly property var stay: (plate?.keys ?? []).filter(key => edit.seats[key] && !edit.pieces[key]?.held)
                    property rect goal
                    readonly property rect wanted: {
                        if (known) return Widgets.box(known, edit.screen);
                        const all = stay.map(key => edit.seats[key].rect);
                        if (!all.length) return goal;
                        const x = Math.min(...all.map(p => p.x)), y = Math.min(...all.map(p => p.y));
                        return Qt.rect(x, y, Math.max(...all.map(p => p.x + p.width)) - x, Math.max(...all.map(p => p.y + p.height)) - y);
                    }
                    onWantedChanged: goal = wanted
                    Component.onCompleted: {
                        plate = known;
                        goal = wanted;
                        const from = edit.seeds[modelData] ?? wanted;
                        for (const [spring, at] of [[slabX, from.x], [slabY, from.y], [slabW, from.width], [slabH, from.height]]) { spring.snap(); spring.value = at; spring.start(); }
                        lined.value = edit.seeds[modelData] ? 0 : 1;
                        lined.start();
                        delete edit.seeds[modelData];
                    }
                    Spring { id: slabX; target: slab.rides ? edit.rideAt.x : slab.goal.x; onTargetChanged: if (slab.rides) snap() }
                    Spring { id: slabY; target: slab.rides ? edit.rideAt.y : slab.goal.y; onTargetChanged: if (slab.rides) snap() }
                    Spring { id: slabW; target: slab.goal.width }
                    Spring { id: slabH; target: slab.goal.height }
                    Spring { id: lined; target: slab.known ? 1 : 0 }
                    Spring { id: fading; target: slab.known ? slab.rides && edit.rideOut ? 0.4 : 0 : slab.stay.length ? 0 : 1 }
                    readonly property bool done: known === null && ![slabX, slabY, slabW, slabH, fading].some(spring => spring.running)
                    onDoneChanged: if (done) Qt.callLater(() => { if (slab?.done) edit.slabs = edit.slabs.filter(group => group !== slab.modelData); })

                    parent: rides || lift.value > 0.01 ? air : ground
                    Spring { id: lift; target: slab.rides ? 1 : 0 }
                    z: -1
                    x: slabX.value
                    y: slabY.value
                    width: slabW.value
                    height: slabH.value
                    opacity: Math.max(0, 1 - fading.value)
                    WidgetGlass {
                        x: -pad
                        y: -pad
                        screen: edit.screen
                        place: Qt.rect(slab.x, slab.y, slab.width, slab.height)
                        lines: slab.plate ? Widgets.lines(slab.plate) : []
                        lined: Math.max(0, Math.min(1, lined.value))
                        shift: slab.rides ? Qt.point(0, 0) : Qt.point(slab.goal.x - slab.x, slab.goal.y - slab.y)
                    }
                    Rectangle {   // the grip, over the middle of its upper edge
                        id: grip
                        parent: air
                        z: 1
                        width: 56
                        height: 8
                        radius: height / 2
                        x: slab.x + (slab.width - width) / 2
                        y: slab.y - height / 2
                        scale: 1 / edit.size * (0.7 + 0.3 * shown.value)
                        opacity: Math.max(0, Math.min(1, shown.value))
                        visible: opacity > 0
                        color: edit.mark
                        Spring { id: shown; target: edit.editing && slab.known && (slab.rides || gripHand.containsMouse || edit.riding === "" && slab.known.keys.includes(edit.hovered)) ? 1 : 0 }
                        MouseArea {
                            id: gripHand
                            property point grab
                            anchors { fill: parent; margins: -10 }
                            enabled: slab.known !== null
                            hoverEnabled: true
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            onPressed: e => {
                                const p = mapToItem(desktop, e.x, e.y);
                                Arrange.pile = "";
                                grab = Qt.point(p.x - slab.x, p.y - slab.y);
                                edit.rideAt = Qt.point(slab.x, slab.y);
                                edit.riding = slab.modelData;
                            }
                            onPositionChanged: e => {
                                if (!slab.rides) return;
                                const p = mapToItem(desktop, e.x, e.y);
                                edit.rideAt = Qt.point(p.x - grab.x, p.y - grab.y);
                                edit.rideOut = p.x < 0 || p.y < 0 || p.x > desktop.width || p.y > desktop.height;
                                if (edit.rideOut) edit.landing = null;
                                else edit.aim([slab.known.columns, slab.known.rows], edit.rideAt, slab.known.keys);
                            }
                            onReleased: drop()
                            onCanceled: drop()
                            function drop() {
                                if (!slab.rides) return;
                                const held = slab.known.keys, out = edit.rideOut;
                                if (out) edit.remove(held);
                                else if (edit.landing) edit.land(held);
                                edit.riding = "";
                                edit.rideOut = false;
                            }
                        }
                    }
                }
            }
            Repeater {
                model: ScriptModel { values: edit.keys }
                Item {
                    id: piece
                    required property string modelData
                    property var widget: null   // the last known: it still shows as it goes
                    readonly property var known: edit.widgets[modelData] ?? null
                    onKnownChanged: if (known) widget = known
                    Component.onCompleted: {
                        widget = known;
                        cell = seat ? seat.rect : Widgets.place(widget, edit.screen);
                        edit.pieces[modelData] = piece;
                        goLeft.snap();
                        goTop.snap();
                        melt.snap();
                    }
                    Component.onDestruction: delete edit.pieces[modelData]

                    readonly property bool isNew: edit.fresh === modelData
                    property bool back: false         // new, and let go outside: into its pile
                    readonly property var seat: edit.seats[modelData] ?? null
                    property rect cell   // the last one: it goes from there
                    onSeatChanged: if (seat) cell = seat.rect
                    readonly property bool joined: seat !== null && seat.plate.members.length > 1
                    readonly property bool rides: joined && edit.riding === seat.plate.group
                    Spring { id: melt; target: piece.joined ? 1 : 0 }   // its own plate gives way to the common one
                    readonly property rect home: !back ? cell
                        : Qt.rect(edit.from.x + (edit.from.width - cell.width) / 2, edit.from.y + (edit.from.height - cell.height) / 2, cell.width, cell.height)
                    property bool held: false
                    property bool out: false          // held outside the desktop
                    property point tip                // the pointer, held
                    property point part: Qt.point(0.5, 0.5)   // and where on it, from 0 to 1
                    // Its corner then. Coming from a pile it grows, from the pointer
                    readonly property point at: Qt.point(tip.x - width * (0.5 + (part.x - 0.5) * grow.value), tip.y - height * (0.5 + (part.y - 0.5) * grow.value))
                    Spring { id: grow; target: piece.back ? edit.from.height / piece.height : 1 }
                    Spring { id: goLeft; target: piece.held ? piece.at.x : piece.rides ? edit.rideAt.x + piece.seat.inside.x : piece.home.x; onTargetChanged: if (piece.held || piece.rides) snap() }
                    Spring { id: goTop; target: piece.held ? piece.at.y : piece.rides ? edit.rideAt.y + piece.seat.inside.y : piece.home.y; onTargetChanged: if (piece.held || piece.rides) snap() }
                    Spring { id: up; target: piece.held || piece.rides ? 1 : 0 }
                    Spring { id: leaving; target: piece.known === null || piece.back ? 1 : piece.out && !piece.isNew || piece.rides && edit.rideOut ? 0.4 : 0; onValueChanged: if (value > 0.99) { if (piece.back) Qt.callLater(edit.forget, piece.modelData); else if (piece.known === null) edit.keys = edit.keys.filter(key => key !== piece.modelData); } }

                    function lift(on) {   // from a pile, as small as there
                        grow.value = edit.from.height / height;
                        part = on;
                        tip = Qt.point(edit.from.x + on.x * edit.from.width, edit.from.y + on.y * edit.from.height);
                        held = true;
                        grow.start();
                    }
                    function carry(p) {
                        tip = p;
                        if (!held) { held = true; if (!isNew) edit.detach(modelData); }
                        out = p.x < 0 || p.y < 0 || p.x > desktop.width || p.y > desktop.height;
                        if (out) edit.landing = null;
                        else edit.aim(Widgets.sizes[widget.size], at, [modelData]);
                    }
                    function drop() {
                        if (!held) return;
                        if (edit.landing) edit.land([modelData]);
                        else if (isNew) back = true;
                        else if (out) { edit.remove([modelData]); return; }   // it goes where it was let go
                        else edit.save();   // no room: where it was, alone
                        held = false;
                    }

                    x: goLeft.value
                    y: goTop.value
                    parent: held || back || rides || up.value > 0.01 ? air : ground
                    width: home.width
                    height: home.height
                    scale: grow.value * (joined ? 1 : 1 + 0.03 * up.value) * (back ? 1 : 1 - 0.3 * leaving.value)
                    opacity: Math.max(0, 1 - leaving.value)

                    WidgetPlate {
                        x: -pad
                        y: -pad
                        widget: piece.widget
                        screen: edit.screen
                        place: Qt.rect(piece.x, piece.y, piece.width, piece.height)
                        now: time.date
                        joined: piece.joined
                        glazed: Math.max(0, Math.min(1, 1 - melt.value))
                    }
                    MouseArea {   // over its own buttons, which rest meanwhile
                        id: hand
                        property point grab
                        anchors.fill: parent
                        enabled: piece.known !== null && !piece.isNew
                        hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: e => { grab = Qt.point(e.x, e.y); Arrange.pile = ""; }
                        onPositionChanged: e => {
                            if (!pressed) return;
                            const p = mapToItem(desktop, e.x, e.y);
                            if (!piece.held && Math.hypot(e.x - grab.x, e.y - grab.y) < 6) return;
                            if (!piece.held) piece.part = Qt.point(grab.x / width, grab.y / height);
                            piece.carry(p);
                        }
                        onReleased: piece.drop()
                        onCanceled: piece.drop()
                        onContainsMouseChanged: if (containsMouse) edit.hovered = piece.modelData; else if (edit.hovered === piece.modelData) edit.hovered = ""
                    }
                    Rectangle {   // the cross, on the corner, as large as if nothing was smaller
                        id: cross
                        width: 26
                        height: 26
                        radius: 13
                        anchors { horizontalCenter: parent.right; verticalCenter: parent.top; horizontalCenterOffset: -6 - 18 * melt.value; verticalCenterOffset: 6 + 20 * melt.value }   // joined, clear of the grip
                        scale: push.factor / edit.size * (0.7 + 0.3 * near.value)
                        opacity: near.value
                        visible: opacity > 0
                        color: edit.mark
                        Spring { id: near; target: edit.editing && !piece.held && edit.riding === "" && piece.known !== null && (hand.containsMouse || crossMouse.containsMouse) ? 1 : 0 }
                        PressSpring { id: push; held: crossMouse.pressed; contentSize: Theme.smallIconSize; symbol: Icons.close }
                        Icon { anchors.centerIn: parent; size: Theme.smallIconSize; path: Icons.close; color: Options.light ? Theme.paperPopup : Theme.dark }
                        MouseArea {
                            id: crossMouse
                            anchors { fill: parent; margins: -4 }
                            hoverEnabled: true
                            onClicked: { Cove.tap(); edit.remove([piece.modelData]); }
                        }
                    }
                }
            }
        }
    }

    WidgetPiles {
        id: piles
        anchors.fill: parent
        edit: edit
        room: edit.below
        shown: edit.gone
        now: time.date
    }
    Item {   // the desktop again, for what is held: over the piles
        id: air
        x: desktop.x
        y: desktop.y
        width: desktop.width
        height: desktop.height
        transformOrigin: Item.TopLeft
        scale: desktop.scale
    }
}
