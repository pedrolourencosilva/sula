import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.common
import qs.options
import qs.services
import qs.state
import qs.widgets

// The desktop while it is edited: the wallpaper with the widgets, smaller, to make room for what goes in
// the bar and on it. The real ones are behind the windows, so these are others, drawn alike.
// A widget is dragged to another place, or out of the desktop to take it away; or its cross does. New ones
// are dragged from the piles under it (WidgetPiles). Let go over another, they join in one plate; pulled
// out of it, one is alone again; by its grip, a plate goes whole.
Item {
    id: edit
    required property var screen
    required property real shown      // 0 as it is, 1 edited
    required property real band       // what the boxes under the bar take
    required property bool editing
    readonly property point inset: Place.inset(screen, width, height)   // where this starts on the screen
    readonly property bool loaded: paper.status !== Image.Loading || late
    // Made as it is offered (Arrange.near), and drawn once out of sight before it moves: the first frame of all of it took 65 to 130 ms (measured 2026-12-22)
    readonly property bool ready: drawn > 1 && complete
    property int drawn: 0
    Connections {
        target: edit.ready ? null : edit.Window.window
        function onFrameSwapped() { if (edit.complete) { if (edit.loaded) edit.drawn++; edit.Window.window.update(); } }
    }
    // Only offered, its widgets and piles come one on each frame: all at once they stopped the menu, and the light under
    // the pointer, for 130 ms and then 80 (measured 2026-12-23). Asked for, the rest at once.
    property var queue: []   // the keys to come
    readonly property bool complete: queue.length === 0 && piles.there >= piles.count
    onCompleteChanged: if (complete) Window.window?.update()
    FrameAnimation {
        running: !edit.complete && !edit.editing
        onTriggered: {
            if (edit.queue.length) { edit.keys = [...edit.keys, edit.queue[0]]; edit.queue = edit.queue.slice(1); }
            else piles.there++;
        }
    }
    function finish() {
        if (complete) return;
        drawn = 0;   // these have to be drawn too
        keys = [...keys, ...queue];
        queue = [];
        piles.there = piles.count;
    }

    property bool late: false         // the picture takes too long: it goes without
    Timer { running: true; interval: 500; onTriggered: edit.late = true }

    // First it covers the windows, then it goes: the real desktop shows through only while both are nearly the same.
    // Short: with the windows and their blur in sight, Hyprland draws half the frames.
    readonly property real veil: Accessibility.reduceMotion ? shown : Math.min(1, shown / 0.12)
    readonly property real gone: Accessibility.reduceMotion ? (shown > 0 ? 1 : 0) : Math.max(0, (shown - 0.12) / 0.88)
    opacity: Math.max(ready ? 0 : 0.0015, veil)   // as GlassReady.unseen: too faint to see, but drawn

    readonly property color mark: Options.light ? Theme.dark : Theme.paperPopup   // what is drawn over the plates
    readonly property int below: Theme.widgetCell   // kept free under it
    Spring { id: top; moves: true; target: edit.band }
    readonly property real fit: {   // in whole pixels, as its picture (`sheet`)
        const wide = screen.width * density;
        return Math.round(wide * Math.min(Theme.editDesktop, (height - top.value - below) / screen.height)) / wide;
    }
    // Of the window: that of `Screen` is rounded up, 2 at a scale of 1.5
    readonly property real density: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    function whole(at) { return Math.round(at * density) / density; }
    readonly property real size: 1 - (1 - fit) * gone

    Loader { id: covers; anchors.fill: parent; source: "EditCovers.qml"; onLoaded: item.active = Qt.binding(() => edit.veil >= 1) }   // not there without the native module
    // Only around the desktop: drawn under it too, it and the shadow took a third of what sula spends on each frame of the
    // move, when the GPU has none to spare (measured 2026-12-23, 4K).
    Item {
        id: hole   // in whole pixels of the screen, or at a scale of 1.5 a line of what is behind shows between two pieces; and inside the corners
        function up(at) { return Math.ceil(at * edit.density - 0.01) / edit.density; }
        function down(at) { return Math.floor(at * edit.density + 0.01) / edit.density; }
        readonly property real inset: up(view.radius * desktop.scale)
        x: Math.max(0, up(desktop.x))
        y: Math.max(0, up(desktop.y))
        width: Math.max(0, Math.min(edit.width, down(desktop.x + desktop.width * desktop.scale)) - x)
        height: Math.max(0, Math.min(edit.height, down(desktop.y + desktop.height * desktop.scale)) - y)
    }
    component Around: Item {   // what is outside the desktop, in four pieces
        id: around
        property Component piece   // as large as the whole
        Repeater {
            model: 4   // above, below, left, right
            Item {
                required property int index
                x: index === 3 ? hole.x + hole.width - 1 : 0
                y: index === 0 ? 0 : index === 1 ? hole.y + hole.height - hole.inset : hole.y + hole.inset
                width: index < 2 ? edit.width : index === 2 ? hole.x + 1 : Math.max(0, edit.width - x)
                height: index === 0 ? hole.y + hole.inset : index === 1 ? Math.max(0, edit.height - y) : hole.height - 2 * hole.inset
                clip: true
                Loader { x: -parent.x; y: -parent.y; width: edit.width; height: edit.height; sourceComponent: around.piece }
            }
        }
    }
    Around { anchors.fill: parent; piece: Item {
        EditBackdrop { anchors.fill: parent; screen: edit.screen; from: edit.inset }
        RectangularShadow {
            x: desktop.x
            y: desktop.y
            width: desktop.width
            height: desktop.height
            transformOrigin: Item.TopLeft
            scale: desktop.scale
            radius: view.radius
            blur: Theme.shadowReach
            offset.y: Theme.shadowDrop
            color: Qt.alpha("black", Theme.shadowStrength)
        }
    } }
    MouseArea { anchors.fill: parent; onClicked: Arrange.back() }

    // --- the widgets ---
    // Each with a key of its own while this lasts, so that taking one away changes no other.
    property var widgets: ({})
    property var keys: []
    property string first: ""   // as they were read
    function read() {
        const list = Widgets.shown(screen), found = {};
        if (JSON.stringify(list) === first) return;
        first = JSON.stringify(list);
        list.forEach((widget, i) => found[i] = widget);
        const all = Object.keys(found);
        widgets = found;
        keys = all.filter(key => keys.includes(key));
        queue = all.filter(key => !keys.includes(key));
        if (editing) finish();
    }
    Component.onCompleted: { read(); if (editing) { finish(); Arrange.desk = edit; } }
    Component.onDestruction: if (Arrange.desk === edit) Arrange.desk = null
    onEditingChanged: if (editing) { Arrange.desk = edit; if (shown === 0) read(); finish(); }   // made before it was asked for: they may have changed since
    onShownChanged: if (shown === 0 && !editing) { first = ""; read(); }   // it may stay, for another time
    function save() { Widgets.put(screen.name, keys.filter(key => key !== fresh).map(key => widgets[key]).filter(Boolean)); }
    function remove(gone) {   // keys, from the file; their plates go on until they are gone
        gone.forEach(detach);
        const left = Object.assign({}, widgets);
        gone.forEach(key => delete left[key]);
        widgets = left;
        save();
    }
    // --- their right click menu (DesktopMenu) ---
    function placed() { return keys.filter(key => key !== fresh && widgets[key]); }
    function list() { return placed().map(key => widgets[key]); }
    function keyOf(widget) { return placed().find(key => Widgets.same(widgets[key], widget)) ?? ""; }
    function change(widget, all) {   // `all`: the list with it in another version
        const key = keyOf(widget), known = placed(), next = Object.assign({}, widgets);
        if (key === "" || known.length !== all.length) return;
        if (pieces[key]) pieces[key].turning = true;   // before: it stays as it is until it is out of sight
        known.forEach((other, i) => next[other] = all[i]);
        widgets = next;
        save();
    }
    function discard(widget) { const key = keyOf(widget); if (key !== "") remove([key]); }
    function widgetAt(at) {   // at a point of the screen
        const p = edit.mapToItem(desktop, at.x - inset.x, at.y - inset.y);
        const key = placed().find(key => { const r = seats[key]?.rect; return r && p.x >= r.x && p.x < r.x + r.width && p.y >= r.y && p.y < r.y + r.height; });
        return key === undefined ? null : widgets[key];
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
        let beside = null, union = null;
        if (joint) {
            beside = Widgets.box(joint.plate, screen);
            const x = Math.min(beside.x, rect.x), y = Math.min(beside.y, rect.y);
            union = Qt.rect(x, y, Math.max(beside.x + beside.width, rect.x + rect.width) - x, Math.max(beside.y + beside.height, rect.y + rect.height) - y);
        }
        landing = Object.assign({ rect, beside, union }, to);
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
        x: edit.gone < 1 ? centre * edit.gone - edit.inset.x * (1 - edit.gone) : edit.whole(centre)
        y: edit.gone < 1 ? middle * edit.gone - edit.inset.y * (1 - edit.gone) : edit.whole(middle)
        readonly property real centre: (edit.width - edit.fit * width) / 2
        readonly property real middle: top.value + (edit.height - top.value - edit.below - edit.fit * height) / 2

        // The wallpaper and the plates at rest are one picture, drawn again only when something in it changes: moving
        // it, or something over it, each frame costs one picture instead of all the glass.
        Item {
            id: sheet
            anchors.fill: parent
            layer.enabled: true
            layer.smooth: true
            layer.textureSize: Qt.size(Math.round(width * edit.fit * edit.density), Math.round(height * edit.fit * edit.density))
            ClippingRectangle {
                id: view
                anchors.fill: parent
                radius: Theme.menuRadius / edit.fit   // always: changing, it would draw the picture again
                color: Theme.darkPopup
                EditPicture { id: paper; screen: edit.screen }
            }
            MouseArea { anchors.fill: parent; onClicked: Arrange.pile = "" }   // only outside it leaves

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
                        onKnownChanged: if (known) { plate = known; gone = []; }
                        readonly property bool rides: edit.riding === modelData
                        // Those taken out of it, for good: let go before it had drawn back, one counted again, and it grew over both
                        property var gone: []
                        readonly property string leaving: known ? "" : (plate?.keys ?? []).filter(key => !edit.seats[key] || edit.pieces[key]?.held || edit.pieces[key]?.turning).join(" ")
                        onLeavingChanged: if (leaving !== "") gone = [...new Set([...gone, ...leaving.split(" ")])]
                        readonly property var stay: (plate?.keys ?? []).filter(key => edit.seats[key] && !edit.pieces[key]?.held && !gone.includes(key))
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
                        onRidesChanged: if (!rides) { slabX.letGo(); slabY.letGo(); }
                        HandSpring { id: slabX; moves: true; target: slab.rides ? edit.rideAt.x : slab.goal.x; onTargetChanged: if (slab.rides) carry() }
                        HandSpring { id: slabY; moves: true; target: slab.rides ? edit.rideAt.y : slab.goal.y; onTargetChanged: if (slab.rides) carry() }
                        Spring { id: slabW; moves: true; target: slab.goal.width }
                        Spring { id: slabH; moves: true; target: slab.goal.height }
                        Spring { id: lined; target: slab.known ? 1 : 0 }
                        Spring { id: fading; target: slab.known ? slab.rides && edit.rideOut ? 0.4 : 0 : slab.stay.length ? 0 : 1 }
                        readonly property bool done: known === null && ![slabX, slabY, slabW, slabH, fading].some(spring => spring.running)
                        onDoneChanged: if (done) Qt.callLater(() => { if (slab?.done) edit.slabs = edit.slabs.filter(group => group !== slab.modelData); })

                        parent: rides || lift.value > 0.01 ? air : ground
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
                            scale: 1 / edit.size * (0.7 + 0.3 * shown.still(1))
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
                        onKnownChanged: if (known && !turning) widget = known
                        property bool turning: false   // into another version: it goes, and comes back as that one
                        function turned() {
                            if (!turning || !known) return;
                            widget = known;
                            if (seat) cell = seat.rect;
                            for (const spring of [goLeft, goTop, melt]) spring.snap();
                            turning = false;
                        }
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
                        onSeatChanged: if (seat && !turning) cell = seat.rect
                        readonly property bool joined: seat !== null && seat.plate.members.length > 1
                        readonly property bool rides: joined && edit.riding === seat.plate.group
                        Spring { id: melt; target: piece.joined ? 1 : 0 }   // its own plate gives way to the common one
                        readonly property rect home: !back ? cell
                            : Qt.rect(edit.from.x + (edit.from.width - cell.width) / 2, edit.from.y + (edit.from.height - cell.height) / 2, cell.width, cell.height)
                        property bool held: false
                        readonly property bool inHand: held || rides
                        onInHandChanged: if (!inHand) { goLeft.letGo(); goTop.letGo(); }
                        property bool out: false          // held outside the desktop
                        property point tip                // the pointer, held
                        property point part: Qt.point(0.5, 0.5)   // and where on it, from 0 to 1
                        // Its corner then. Coming from a pile it grows, from the pointer
                        readonly property point at: Qt.point(tip.x - width * (0.5 + (part.x - 0.5) * grow.value), tip.y - height * (0.5 + (part.y - 0.5) * grow.value))
                        Spring { id: grow; moves: true; target: piece.back ? edit.from.height / piece.height : 1 }
                        HandSpring { id: goLeft; moves: true; target: piece.held ? piece.at.x : piece.rides ? edit.rideAt.x + piece.seat.inside.x : piece.home.x; onTargetChanged: if (piece.held || piece.rides) carry() }
                        HandSpring { id: goTop; moves: true; target: piece.held ? piece.at.y : piece.rides ? edit.rideAt.y + piece.seat.inside.y : piece.home.y; onTargetChanged: if (piece.held || piece.rides) carry() }
                        Spring { id: up; moves: true; target: piece.held || piece.rides ? 1 : 0 }
                        Spring { id: leaving; target: piece.known === null || piece.back || piece.turning ? 1 : piece.out && !piece.isNew || piece.rides && edit.rideOut ? 0.4 : 0; onValueChanged: if (value > 0.99) { if (piece.back) Qt.callLater(edit.forget, piece.modelData); else if (piece.known !== null) { if (piece.turning) Qt.callLater(piece.turned); } else edit.keys = edit.keys.filter(key => key !== piece.modelData); } }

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
                        scale: grow.value * (joined ? 1 : 1 + 0.03 * up.value) * (back ? 1 : 1 - 0.3 * leaving.still(0))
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
                            visible: piece.known !== null && !piece.turning
                            enabled: !piece.isNew   // turned off it still gives its cursor: the pile that holds a new one is no longer under the pointer
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            function spot(e) { const p = mapToItem(edit, e.x, e.y); return Qt.point(p.x + edit.inset.x, p.y + edit.inset.y); }   // on the screen
                            hoverEnabled: true
                            cursorShape: piece.held || pressedButtons & Qt.LeftButton ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            onPressed: e => {
                                if (e.button === Qt.RightButton) { if (!piece.held) Menus.desktopPressed(edit.screen, spot(e), piece.known); return; }
                                grab = Qt.point(e.x, e.y);
                                Arrange.pile = "";
                            }
                            onClicked: e => { if (e.button === Qt.RightButton && !piece.held) { Arrange.pile = ""; Menus.desktop(edit.screen, spot(e), piece.known); } }
                            onPositionChanged: e => {
                                if (!(pressedButtons & Qt.LeftButton)) return;
                                const p = mapToItem(desktop, e.x, e.y);
                                if (!piece.held && Math.hypot(e.x - grab.x, e.y - grab.y) < 6) return;
                                if (!piece.held) piece.part = Qt.point(grab.x / width, grab.y / height);
                                piece.carry(p);
                            }
                            onReleased: e => { if (e.button === Qt.LeftButton) piece.drop(); else if (!containsMouse) Menus.abandon(); }
                            onCanceled: { piece.drop(); Menus.abandon(); }
                            onContainsMouseChanged: if (containsMouse) edit.hovered = piece.modelData; else if (edit.hovered === piece.modelData) edit.hovered = ""
                        }
                        // On the corner, as large as if nothing was smaller: "more", with the menu of the right button, and the cross.
                        // Joined, clear of the grip.
                        readonly property bool pointed: edit.editing && !held && edit.riding === "" && known !== null && (hand.containsMouse || cross.pointed || dots.pointed)
                        Corner {
                            id: cross
                            path: Icons.close
                            onClicked: { Cove.tap(); edit.remove([piece.modelData]); }
                        }
                        Corner {
                            id: dots
                            path: Icons.more
                            aside: (width + 6) / edit.size
                            onClicked: {
                                Arrange.pile = "";
                                const p = mapToItem(edit, width / 2, height + 8);
                                Menus.desktop(edit.screen, Qt.point(p.x + edit.inset.x, p.y + edit.inset.y), piece.known);
                            }
                        }
                        component Corner: Rectangle {
                            id: corner
                            property string path: ""
                            property real aside: 0   // to the left of the corner
                            readonly property bool pointed: cornerMouse.containsMouse
                            signal clicked()
                            width: 26
                            height: 26
                            radius: 13
                            anchors { horizontalCenter: parent.right; verticalCenter: parent.top; horizontalCenterOffset: -6 - 18 * melt.value - aside; verticalCenterOffset: 6 + 20 * melt.value }
                            scale: push.factor / edit.size * (0.7 + 0.3 * near.still(1))
                            opacity: near.value
                            visible: opacity > 0
                            color: edit.mark
                            Spring { id: near; target: piece.pointed ? 1 : 0 }
                            PressSpring { id: push; held: cornerMouse.pressed; contentSize: Theme.smallIconSize; symbol: corner.path }
                            Icon { anchors.centerIn: parent; size: Theme.smallIconSize; path: corner.path; color: Options.light ? Theme.paperPopup : Theme.dark }
                            MouseArea {
                                id: cornerMouse
                                anchors { fill: parent; margins: -4 }
                                hoverEnabled: true
                                onClicked: corner.clicked()
                            }
                        }
                    }
                }
            }
        }
        Rectangle {   // where what is held would go, alone
            id: outline
            readonly property var to: edit.landing && !edit.landing.union ? edit.landing.rect : null
            property rect last
            onToChanged: if (to) {
                last = to;
                if (seen.value < 0.01) { goX.snap(); goY.snap(); }
            }
            Spring { id: goX; moves: true; target: outline.last.x }
            Spring { id: goY; moves: true; target: outline.last.y }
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
        Rectangle {   // what it would make, joined: grows out of the plate that is there, under what is held
            id: union
            readonly property var to: edit.landing?.union ?? null
            property rect last
            onToChanged: if (to) {
                const from = edit.landing.beside;
                if (lit.value < 0.01) for (const [spring, at] of [[unionX, from.x], [unionY, from.y], [unionW, from.width], [unionH, from.height]]) { spring.snap(); spring.value = at; }
                last = to;
                for (const spring of [unionX, unionY, unionW, unionH]) spring.start();
            }
            Spring { id: unionX; moves: true; target: union.last.x }
            Spring { id: unionY; moves: true; target: union.last.y }
            Spring { id: unionW; moves: true; target: union.last.width }
            Spring { id: unionH; moves: true; target: union.last.height }
            Spring { id: lit; target: union.to ? 1 : 0 }
            x: unionX.value
            y: unionY.value
            width: unionW.value
            height: unionH.value
            radius: Theme.menuRadius
            color: "transparent"
            border { width: 2 / edit.size; color: edit.mark }
            opacity: Math.max(0, Math.min(1, lit.value))
            visible: opacity > 0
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
