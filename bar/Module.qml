import QtQuick
import qs.common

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

    readonly property bool carried: Arrange.held === key
    readonly property bool editable: Arrange.screen === row.screenName
    readonly property string zone: Arrange.zoneOf(key)
    readonly property real size: item && item.visible && item.width > 0 ? Math.ceil(item.width) + lead : 0
    onSizeChanged: { row.measure(key, size); if (carried) Qt.callLater(picture); }
    onCarriedChanged: if (carried) Qt.callLater(picture)

    // What is carried shows this. Taken on every lift, also from the box of what is off, where the
    // module has only just been loaded.
    function picture() { if (editable && carried && size > 0) grab(); }   // not on the bars of the other screens, whose ink may be another
    function grab(done) {
        holder.grabToImage(result => {
            Arrange.shots = Object.assign({}, Arrange.shots, { [key]: result });
            if (done) done();
        }, Qt.size(Math.ceil(holder.width * Screen.devicePixelRatio), Math.ceil(holder.height * Screen.devicePixelRatio)));
    }

    x: across.value
    z: carried ? 3 : 1
    width: size
    height: Theme.barHeight

    // Slides only while the bar is edited: otherwise it is where it has to be at once.
    Spring { id: across; target: module.at; onTargetChanged: if (!module.editable || Arrange.resizing > 0) snap() }
    Spring { id: lift; target: module.editable && (module.carried || mouse.containsMouse) ? 1 : 0 }

    Rectangle {
        x: module.lead
        y: 4 + 2 * lift.value
        width: parent.width - module.lead
        height: parent.height - 8
        radius: 7
        color: module.row.plate
        border { width: 1; color: Theme.outline }
        opacity: Math.max(0, Math.min(1, lift.value))
        visible: opacity > 0.01
    }
    Item {
        id: holder
        x: module.lead
        y: 2 * lift.value
        width: parent.width - module.lead
        height: parent.height
        Loader {
            id: loader
            readonly property color barInk: module.row.ink
            active: module.zone !== "removed" || module.carried
            sourceComponent: module.piece
        }
    }
    MouseArea {
        id: mouse
        anchors { fill: parent; leftMargin: module.lead }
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
        onPressed: e => start = mapToItem(null, e.x, e.y)
        onPositionChanged: e => {
            if (!pressed) return;
            const p = mapToItem(null, e.x, e.y);
            if (!module.carried) {
                if (Math.abs(p.x - start.x) < 4 && p.y < Theme.barHeight) return;
                const centre = module.mapToItem(null, module.lead + (module.width - module.lead) / 2, module.height / 2);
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
