import QtQuick

// For a list in a menu that changes by itself. Once the pointer has moved over it, no line moves away from under it until it
// leaves. What comes goes to the end. In a menu with no room below, which would grow up and take every line with it, the
// height waits too, and what comes is a scroll away. What goes leaves its name in its place, faint, with nothing to click.
HoverHandler {
    id: hold
    property bool climbs: false   // set by MenuHost, through the menu
    property bool busy: false     // a right click menu of one of its lines is open
    property real wanted: 0
    property real height: 0
    // Opening, the list may come under a pointer that rests: that one holds nothing.
    property bool moved: false
    property point last: Qt.point(-1, -1)
    readonly property bool steady: moved || busy
    readonly property bool held: climbs && steady

    onPointChanged: {
        const now = point.scenePosition;
        if (hovered && last.x >= 0 && (now.x !== last.x || now.y !== last.y)) moved = true;
        last = hovered ? Qt.point(now.x, now.y) : Qt.point(-1, -1);
    }
    onHoveredChanged: if (!hovered) { moved = false; last = Qt.point(-1, -1); }
    onWantedChanged: if (!held) height = wanted
    onHeldChanged: if (!held) height = wanted
    Component.onCompleted: height = wanted

    // The list to show: `before` in the same order, then the new ones of `now`. A line that lost what it was about is
    // `{ lost: name }`, unless `there(it)` says that it only went to another part of the menu.
    property var names: []   // of the lines, as what is gone cannot be asked
    function merge(before, now, there) {
        const fresh = now.filter(one => !before.includes(one)), list = [];
        before.forEach((one, i) => {
            if (now.includes(one)) { list.push(one); return; }
            if (!steady || !names[i] || there(one)) return;
            const back = fresh.findIndex(other => other.name === names[i]);
            list.push(back >= 0 ? fresh.splice(back, 1)[0] : { lost: names[i] });
        });
        const all = list.concat(fresh);
        names = all.map(one => one.lost ?? one.name);
        return all;
    }
}
