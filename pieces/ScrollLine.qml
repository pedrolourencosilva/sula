import QtQuick
import qs.common

// Where a long list is, and how long: a thin line at its side, there while it scrolls or the pointer
// moves over it (not over a list inside it, which has its own), and gone a moment later. Under the pointer it thickens, and can be dragged.
// Made by ScrollEdges, only for what does not fit.
Item {
    id: line
    required property Flickable viewport
    required property Item over
    property int out: 0
    signal taken()   // dragged: what else moves the list stops

    readonly property real track: height - 2 * Theme.scrollLineGap
    readonly property real size: Math.min(track, Math.max(Theme.scrollLineLeast, track * viewport.height / Math.max(1, viewport.contentHeight)))
    readonly property real end: Math.max(1, viewport.contentHeight - viewport.height)
    readonly property real at: Math.max(0, Math.min(1, (viewport.contentY - viewport.originY) / end))

    anchors.fill: parent
    z: 1

    HoverHandler {
        id: list   // not on the line itself, which would keep the pointer from what is under it
        parent: line.over
        property point last: Qt.point(-1, -1)
        onPointChanged: {   // Qt also tells it again with the pointer still
            const now = point.scenePosition;
            if (!hovered || now.x === last.x && now.y === last.y) return;
            last = Qt.point(now.x, now.y);
            near.restart();
        }
        onHoveredChanged: {
            ScrollLines.point(line.viewport, hovered);
            if (!hovered) Qt.callLater(line.leave);
        }
    }
    function leave() { if (!list.hovered && !side.hovered) { rest.stop(); near.stop(); } }   // or it stayed beside the one of the page
    // The room of the line at its thickest, from top to bottom: it stays while the pointer is there, on its way to it. With `out`
    // that is off the list, and it went as one reached for it.
    readonly property real room: Theme.scrollLineHeld + 2 * Theme.scrollLineGap
    Item {
        anchors { right: parent.right; rightMargin: -line.out }
        width: line.room
        height: parent.height
        HoverHandler { id: side; onHoveredChanged: if (!hovered) near.restart() }
    }
    readonly property bool covered: ScrollLines.covers(viewport)
    Component.onDestruction: ScrollLines.point(viewport, false)
    Connections { target: line.viewport; function onContentYChanged() { rest.restart(); } }
    Timer { id: rest; interval: 1000 }   // it scrolled
    Timer { id: near; interval: 1000 }   // the pointer moved
    Spring { id: come; target: rest.running || (near.running || side.hovered) && !line.covered || grip.containsMouse || grip.pressed ? 1 : 0 }
    Spring { id: thick; moves: true; target: grip.containsMouse || grip.pressed ? 1 : 0 }

    Rectangle {
        anchors { right: parent.right; rightMargin: Theme.scrollLineGap - line.out }
        y: Theme.scrollLineGap + line.at * (line.track - line.size)
        width: Theme.scrollLine + (Theme.scrollLineHeld - Theme.scrollLine) * thick.value
        height: line.size
        radius: width / 2
        visible: opacity > 0.005
        opacity: Math.max(0, Math.min(1, come.value))
        color: BarTone.lit(thick.value)

        MouseArea {
            id: grip
            property real held: 0   // where along the line it was taken
            anchors { right: parent.right; rightMargin: -Theme.scrollLineGap }
            width: line.room   // all of it from the start, though the line is still thin
            height: parent.height
            hoverEnabled: true
            preventStealing: true
            onPressed: e => { held = e.y; line.viewport.cancelFlick(); line.taken(); }
            onPositionChanged: e => {
                if (!pressed || line.track <= line.size) return;
                const y = mapToItem(line, 0, e.y).y - held - Theme.scrollLineGap;
                line.viewport.contentY = line.viewport.originY + Math.max(0, Math.min(1, y / (line.track - line.size))) * line.end;
            }
        }
    }
}
