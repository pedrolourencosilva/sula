import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.common
import qs.common.options
import qs.common.state

// The desktop while it is edited: the wallpaper with the widgets, smaller, to make room for what goes in
// the bar and on it. The real ones are behind the windows, so these are others, drawn alike.
// A widget is dragged to another place, or out of the desktop to take it away; or its cross does. New ones
// are dragged from the piles beside it (WidgetPiles). Let go over another, they join in one plate; pulled
// out of it, one is alone again; by its grip, a plate goes whole.
Item {
    id: edit
    required property var screen
    required property real shown      // 0 as it is, 1 edited
    required property real band       // what the boxes beside the bar take, from it
    required property bool editing
    // It has the whole screen, under the bar too. The side is the one chosen, at once: the bar may still be on its way
    readonly property string side: Place.barTo
    readonly property bool upright: Place.isUpright(side)
    readonly property rect area: {   // what the bar leaves
        const bar = whole(Theme.barHeight);
        return Qt.rect(side === "left" ? bar : 0, side === "top" ? bar : 0, width - (upright ? bar : 0), height - (upright ? 0 : bar));
    }
    // On another side all of this moves: from where it was, not from nothing
    property var before: null
    onSideChanged: Qt.callLater(slide)   // once all is worked out for it, and before it is drawn
    function slide() {
        const from = before;
        if (!from) return;
        moveX.go(from.x - desktop.centre);
        moveY.go(from.y - desktop.middle);
        grow.go(from.fit - fit);
    }
    function note() { before = editing && gone === 1 ? { x: desktop.centre + moveX.value, y: desktop.middle + moveY.value, fit: fit + grow.value } : null; }
    Connections { target: Arrange; function onBarHeldChanged() { if (Arrange.barHeld) edit.note(); } }
    component Way: Spring {
        moves: true
        function go(by) { if (by === 0) return; value = by; span = Math.abs(by); start(); }
    }
    Way { id: moveX }
    Way { id: moveY }
    Way { id: grow }
    readonly property bool still: Math.abs(moveX.value) < 1.5 && Math.abs(moveY.value) < 1.5 && Math.abs(grow.value) * width < 1.5 && Math.abs(beside.value - beside.target) < 1.5
    required property bool stripped   // the boxes, the piles and "Done" are out of the way of the bar
    Spring { id: aside; target: edit.stripped ? 0 : 1 }
    readonly property bool loaded: paper.status !== Image.Loading || late
    // Made as it is offered (Arrange.near), and drawn once out of sight before it moves: the first frame of all of it took 65 to 130 ms (measured)
    readonly property bool ready: drawn > 1 && complete
    property int drawn: 0
    Connections {
        target: edit.ready ? null : edit.Window.window
        function onFrameSwapped() { if (edit.complete) { if (edit.loaded) edit.drawn++; edit.Window.window.update(); } }
    }
    // Only offered, its widgets and piles come one on each frame: all at once they stopped the menu, and the light under
    // the pointer, for 130 ms and then 80 (measured). Asked for, the rest at once.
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
    // The boxes are beside the bar, on any side, and the piles where no menu of it reaches: under the desktop, or over it with the bar at the bottom
    readonly property bool hung: side === "bottom"
    readonly property int below: Theme.widgetCell   // kept free for the piles
    Spring { id: beside; moves: true; target: edit.band }
    readonly property real start: upright ? 2 * Theme.widgetGap : hung ? below : beside.value   // the height there is for it, and from where
    readonly property real high: area.height - below - (upright ? start : beside.value)
    readonly property real fit: {   // in whole pixels, as its picture (`sheet`)
        const wide = screen.width * density;
        const across = upright ? (area.width - beside.value - 2 * Theme.widgetGap) / screen.width : 1;
        return Math.round(wide * Math.min(Theme.editDesktop, high / screen.height, across)) / wide;
    }
    // Of the window: that of `Screen` is rounded up, 2 at a scale of 1.5
    readonly property real density: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    function whole(at) { return Math.round(at * density) / density; }
    readonly property real size: 1 - (1 - fit - grow.value) * gone
    // For what is on it (EditSlab, EditPiece, EditLanding): the desktop, with its plates at rest and what is held over it
    readonly property alias desktop: desktop
    readonly property alias ground: ground
    readonly property alias air: air

    Loader { id: covers; anchors.fill: parent; source: "EditCovers.qml"; onLoaded: item.active = Qt.binding(() => edit.veil >= 1) }   // not there without the native module
    // Only around the desktop: drawn under it too, it and the shadow took a third of what sula spends on each frame of the
    // move, when the GPU has none to spare (measured, 4K).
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
        EditBackdrop { anchors.fill: parent; screen: edit.screen }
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
    MouseArea {
        anchors.fill: parent
        property bool apart: false   // pressed while the bar was on its way: meant for it
        onPressed: apart = Arrange.barAway
        onClicked: if (!apart) Arrange.back()
    }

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
        const p = edit.mapToItem(desktop, at.x, at.y);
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
        x: edit.gone < 1 ? centre * edit.gone : edit.whole(centre + moveX.value)
        y: edit.gone < 1 ? middle * edit.gone : edit.whole(middle + moveY.value)
        readonly property real centre: {   // of all there is, but off the boxes
            const spare = edit.area.width - edit.fit * width;
            return edit.area.x + (edit.side === "left" ? Math.max(beside.value, spare / 2) : edit.side === "right" ? Math.min(spare - beside.value, spare / 2) : spare / 2);
        }
        readonly property real middle: edit.area.y + edit.start + (edit.high - edit.fit * height) / 2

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
                    EditSlab { desk: edit }
                }
                Repeater {
                    model: ScriptModel { values: edit.keys }
                    EditPiece { desk: edit; now: time.date }
                }
            }
        }
        EditLanding { anchors.fill: parent; desk: edit }
    }

    WidgetPiles {
        id: piles
        x: edit.area.x; y: edit.area.y; width: edit.area.width; height: edit.area.height
        visible: aside.value > 0.001
        edit: edit
        room: edit.below
        shown: edit.gone * Math.max(0, Math.min(1, aside.value))
        now: time.date
    }
    BarInHand { anchors.fill: parent; edit: edit }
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
