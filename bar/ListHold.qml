import QtQuick

// The height of a list in a menu that has no room below: growing, it would move every line up, away from under a pointer
// about to click. So once the pointer has moved over the list, the menu keeps its size until it leaves: what comes meanwhile
// is at the end of the list, a scroll away.
HoverHandler {
    id: hold
    property bool climbs: false   // set by MenuHost, through the menu
    property bool busy: false     // a right click menu of one of its lines is open
    property real wanted: 0
    property real height: 0
    // Opening, the list may come under a pointer that rests: that one holds nothing.
    property bool moved: false
    property point last: Qt.point(-1, -1)
    readonly property bool held: climbs && (moved || busy)

    onPointChanged: {
        const now = point.scenePosition;
        if (hovered && last.x >= 0 && (now.x !== last.x || now.y !== last.y)) moved = true;
        last = hovered ? Qt.point(now.x, now.y) : Qt.point(-1, -1);
    }
    onHoveredChanged: if (!hovered) { moved = false; last = Qt.point(-1, -1); }
    onWantedChanged: if (!held) height = wanted
    onHeldChanged: if (!held) height = wanted
    Component.onCompleted: height = wanted
}
