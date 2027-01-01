import QtQuick
import qs.common
import qs.common.state

// A piece of the bar, placed by BarModules. While the bar is edited it is picked up and dragged.
// Taken out of the bar it is not loaded.
Item {
    id: module
    required property string key
    required property var row          // BarModules
    required property Component piece
    property int lead: 0               // the space before it
    property real at: 0                // where the row puts it
    readonly property alias item: loader.item
    readonly property alias held: holder   // what its menu hangs from

    readonly property bool carried: Arrange.held === key
    readonly property bool editable: Arrange.screen === row.screenName
    readonly property string zone: Arrange.zoneOf(key)
    readonly property real size: item && item.visible && extent > 0 ? Math.ceil(extent - 0.1) + lead : 0   // along the bar; the hair a spring goes past its end is not a pixel more
    readonly property real extent: (Place.upright ? item?.height : item?.width) ?? 0
    readonly property real taken: size * (1 - leave)   // of the bar: less and less as it goes
    onTakenChanged: row.measure(key, taken)
    onSizeChanged: { if (carried) Qt.callLater(picture); }
    onCarriedChanged: if (carried) Qt.callLater(picture)

    function centre() { return row.onScreen(mapToItem(null, leadX + (width - leadX) / 2, leadY + (height - leadY) / 2)); }

    // What is carried shows this. Taken on every lift, also from the box of what is off, where the
    // module has only just been loaded.
    function picture() { if (editable && carried && size > 0) grab(); }   // not on the bars of the other screens, whose ink may be another
    function grab(done) {
        holder.grabToImage(result => {
            Arrange.shots = Object.assign({}, Arrange.shots, { [key]: result });
            if (done) done();
        }, Qt.size(Math.ceil(holder.width * Screen.devicePixelRatio), Math.ceil(holder.height * Screen.devicePixelRatio)));
    }

    readonly property bool upright: Place.upright
    readonly property real leadX: upright ? 0 : space.value
    readonly property real leadY: upright ? space.value : 0
    Spring { id: space; moves: true; target: module.lead; onTargetChanged: if (!module.editable) snap() }   // another neighbour, as the bar is edited
    x: upright ? 0 : across.value
    y: upright ? across.value : 0
    z: carried ? 3 : 1
    width: upright ? Theme.barHeight : size
    height: upright ? size : Theme.barHeight

    // Slides only while the bar is edited: otherwise it is where it has to be at once.
    Spring { id: across; moves: true; target: module.at; onTargetChanged: if (!module.editable || Arrange.resizing > 0 || Math.abs(target - value) <= 1) snap() }   // a pixel is no slide, and kept the bar drawing 0.4 s more
    readonly property real leave: Math.max(0, Math.min(1, leaving.value))   // taken out from the right click menu
    Spring { id: leaving; moves: true; target: Arrange.leaving === module.key ? 1 : 0; onRunningChanged: if (!running && target === 1) Arrange.gone(module.key) }
    Spring { id: lift; target: module.editable && (module.carried || mouse.containsMouse) ? 1 : 0 }

    Rectangle {
        x: module.leadX + (module.upright ? 4 : 0)
        y: module.leadY + (module.upright ? 0 : 4) + 2 * lift.value
        width: module.upright ? parent.width - 8 : module.size - module.lead
        height: module.upright ? module.size - module.lead : parent.height - 8
        radius: 7
        color: module.row.plate
        border { width: 1; color: Theme.outline }
        opacity: Math.max(0, Math.min(1, lift.value))
        visible: opacity > 0.01
    }
    Item {
        id: holder
        x: module.leadX
        y: module.leadY + 2 * lift.value
        width: module.upright ? parent.width : module.size - module.lead
        height: module.upright ? module.size - module.lead : parent.height
        scale: 1 - module.leave   // it stays inside the room that closes, off the ones beside it
        transformOrigin: module.upright ? Item.Top : Item.Left
        Loader {
            id: loader
            readonly property color barInk: module.row.ink
            readonly property bool barLit: Menus.barModule === module.key && Menus.barHeld === module.row.screenName   // its right click menu is open
            active: module.zone !== "removed" || module.carried
            sourceComponent: module.piece
        }
    }
    MouseArea {
        id: mouse
        anchors { fill: parent; leftMargin: module.leadX; topMargin: module.leadY }
        enabled: module.editable
        visible: enabled
        hoverEnabled: true
        onContainsMouseChanged: {
            if (containsMouse) Arrange.hovered = module.key;
            else if (Arrange.hovered === module.key) Arrange.hovered = "";
        }
        acceptedButtons: Qt.LeftButton
        cursorShape: module.carried ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point start
        onPressed: e => start = module.row.onScreen(mapToItem(null, e.x, e.y))
        onPositionChanged: e => {
            if (!pressed) return;
            const p = module.row.onScreen(mapToItem(null, e.x, e.y));
            if (!module.carried) {
                if (Math.abs(Place.alongOf(Place.bar, p.x - start.x, p.y - start.y)) < 4 && module.row.away(p) < Theme.barHeight) return;
                const centre = module.centre();
                Arrange.lift(module.key, centre, start);
            }
            module.row.carry(module.key, p);
        }
        onReleased: {
            if (module.carried) Arrange.release();
            else if (containsMouse) module.row.openMenu(module.key, holder);
        }
        onCanceled: Arrange.release()
    }
}
