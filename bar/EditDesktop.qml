import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.common

// The desktop while it is edited: the wallpaper with the widgets, smaller, to make room for what goes in
// the bar and on it. The real ones are behind the windows, so these are others, drawn alike.
// A widget is dragged to another place, or out of the desktop to take it away; or its cross does. New ones
// are dragged from the piles under it (WidgetPiles).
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
    function move(key, to) {
        if (key === fresh) fresh = "";
        else if (["corner", "column", "row"].every(name => widgets[key][name] === to[name])) return;
        widgets = Object.assign({}, widgets, { [key]: Object.assign({}, widgets[key], to) });
        save();
    }
    function remove(key) {   // from the file; its plate goes on until it is gone
        const left = Object.assign({}, widgets);
        delete left[key];
        widgets = left;
        save();
    }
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

        Rectangle {   // where the one held would go
            id: outline
            property var held: null
            readonly property var to: held?.landing ?? null
            property rect last
            onToChanged: if (to) {
                const p = Widgets.place(Object.assign({}, held.widget, to), edit.screen);
                last = p;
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

        Item {
            id: ground
            anchors.fill: parent
            Repeater {
                model: ScriptModel { values: edit.keys }
                Item {
                    id: piece
                    required property string modelData
                    property var widget: null   // the last known: it still shows as it goes
                    readonly property var known: edit.widgets[modelData] ?? null
                    onKnownChanged: if (known) widget = known
                    Component.onCompleted: { widget = known; edit.pieces[modelData] = piece; goLeft.snap(); goTop.snap(); }
                    Component.onDestruction: delete edit.pieces[modelData]

                    readonly property bool isNew: edit.fresh === modelData
                    property bool back: false         // new, and let go outside: into its pile
                    readonly property rect cell: widget ? Widgets.place(widget, edit.screen) : Qt.rect(0, 0, 1, 1)
                    readonly property rect home: !back ? cell
                        : Qt.rect(edit.from.x + (edit.from.width - cell.width) / 2, edit.from.y + (edit.from.height - cell.height) / 2, cell.width, cell.height)
                    property bool held: false
                    property bool out: false          // held outside the desktop
                    property point tip                // the pointer, held
                    property point part: Qt.point(0.5, 0.5)   // and where on it, from 0 to 1
                    // Its corner then. Coming from a pile it grows, from the pointer
                    readonly property point at: Qt.point(tip.x - width * (0.5 + (part.x - 0.5) * grow.value), tip.y - height * (0.5 + (part.y - 0.5) * grow.value))
                    Spring { id: grow; target: piece.back ? edit.from.height / piece.height : 1 }
                    property var landing: null        // the cell it would go to
                    Spring { id: goLeft; target: piece.held ? piece.at.x : piece.home.x; onTargetChanged: if (piece.held) snap() }
                    Spring { id: goTop; target: piece.held ? piece.at.y : piece.home.y; onTargetChanged: if (piece.held) snap() }
                    Spring { id: up; target: piece.held ? 1 : 0 }
                    Spring { id: leaving; target: piece.known === null || piece.back ? 1 : piece.out && !piece.isNew ? 0.4 : 0; onValueChanged: if (value > 0.99) { if (piece.back) Qt.callLater(edit.forget, piece.modelData); else if (piece.known === null) edit.keys = edit.keys.filter(key => key !== piece.modelData); } }

                    function lift(on) {   // from a pile, as small as there
                        grow.value = edit.from.height / height;
                        part = on;
                        tip = Qt.point(edit.from.x + on.x * edit.from.width, edit.from.y + on.y * edit.from.height);
                        held = true;
                        grow.start();
                    }
                    function carry(p) {
                        tip = p;
                        held = true;
                        out = p.x < 0 || p.y < 0 || p.x > desktop.width || p.y > desktop.height;
                        landing = out ? null : Widgets.nearest(widget, at,
                            edit.keys.filter(key => key !== modelData && key !== edit.fresh && edit.widgets[key]).map(key => edit.widgets[key]), edit.screen);
                        outline.held = piece;
                    }
                    function drop() {
                        if (!held) return;
                        const to = landing, away = out;
                        landing = null;
                        if (isNew && !to) { back = true; held = false; return; }
                        if (away) edit.remove(modelData);
                        else if (to) edit.move(modelData, to);
                        held = away;   // taken away, it goes where it was let go
                    }

                    x: goLeft.value
                    y: goTop.value
                    parent: held || back || up.value > 0.01 ? air : ground
                    width: home.width
                    height: home.height
                    scale: grow.value * (1 + 0.03 * up.value) * (back ? 1 : 1 - 0.3 * leaving.value)
                    opacity: Math.max(0, 1 - leaving.value)

                    WidgetPlate {
                        x: -pad
                        y: -pad
                        widget: piece.widget
                        screen: edit.screen
                        place: Qt.rect(piece.x, piece.y, piece.width, piece.height)
                        now: time.date
                        covered: false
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
                    }
                    Rectangle {   // the cross, on the corner, as large as if nothing was smaller
                        id: cross
                        width: 26
                        height: 26
                        radius: 13
                        anchors { horizontalCenter: parent.right; verticalCenter: parent.top; horizontalCenterOffset: -6; verticalCenterOffset: 6 }
                        scale: push.factor / edit.size * (0.7 + 0.3 * near.value)
                        opacity: near.value
                        visible: opacity > 0
                        color: Theme.paperPopup
                        Spring { id: near; target: edit.editing && !piece.held && piece.known !== null && (hand.containsMouse || crossMouse.containsMouse) ? 1 : 0 }
                        PressSpring { id: push; held: crossMouse.pressed; contentSize: Theme.smallIconSize; symbol: Icons.close }
                        Icon { anchors.centerIn: parent; size: Theme.smallIconSize; path: Icons.close; color: Theme.dark }
                        MouseArea {
                            id: crossMouse
                            anchors { fill: parent; margins: -4 }
                            hoverEnabled: true
                            onClicked: { Cove.tap(); edit.remove(piece.modelData); }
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
