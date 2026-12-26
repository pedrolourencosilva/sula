import QtQuick
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// The list of what the launcher found, with the lines of an app under it when they are out. The selection is one box that
// moves; the keyboard brings it into view, and the pointer selects what is under it.
Item {
    id: view
    required property bool active   // the pointer selects and clicks
    required property real rowsTop  // where the rows start
    required property real room     // the most they can take
    required property int gap       // around them
    signal opened()                 // a click opened something, and the launcher closes

    readonly property int arrowWidth: 24
    readonly property bool onArrow: mouse.onArrow
    readonly property bool pressed: mouse.pressed
    readonly property real rowsBottom: viewport.y + viewport.height

    // All the rows, and as many in sight as fit (with the actions unfolded). With more than fit, most of a row says so, which
    // the soft edge leaves half seen. A long menu of an app scrolls too.
    readonly property real fullHeight: Launch.results.length * Theme.launcherRow + actionsHeight(Launch.unfolded)
    readonly property real viewHeight: Math.min(fullHeight, (Theme.launcherAppRows + 0.7) * Theme.launcherRow + actionsHeight(Launch.unfolded), room)
    function rowTop(index) { return index * Theme.launcherRow + (Launch.unfolded >= 0 && Launch.unfolded < index ? actionsHeight(Launch.unfolded) : 0); }
    // The lines of an app's menu, and the room after them, which tells where it ends.
    readonly property int lineHeight: Theme.menuRowHeight
    readonly property int lineTop: gap / 2   // between the app and the first
    function actionsHeight(index) {
        const lines = index < 0 ? 0 : Launch.results[index]?.lines?.length ?? 0;
        return lines === 0 ? 0 : lineTop + lines * lineHeight + gap;
    }

    Item {
        id: viewport
        x: view.gap
        y: view.rowsTop
        width: parent.width - 2 * view.gap
        height: view.viewHeight
        clip: true
        layer.enabled: edges.active
        layer.effect: edges.effect
        ScrollEdges { id: edges; parent: viewport.parent; viewport: rows; over: mouse; out: 8; onTaken: scroll.stop() }

        Rectangle {   // outside the ListView so its delegate culling cannot hide the highlight
            visible: Launch.results.length > 0 && Launch.current?.kind !== "none"
            y: place.value
            width: viewport.width
            height: Math.max(0, tall.value)
            radius: Theme.tileRadius
            color: Theme.highlight
            QuickSpring {
                id: place; moves: true; quick: true
                // Keep the spring in viewport coordinates as the rows scroll past.
                target: (mouse.following && mouse.hoverRow?.index === Launch.selected
                    ? mouse.hoverRow.y : view.rowTop(Launch.selected))
                    + (Launch.action >= 0 ? Theme.launcherRow + view.lineTop + Launch.action * view.lineHeight : 0)
                    - (scroll.quick && scroll.running ? scroll.target : rows.contentY)   // it stays still, and the rows go under it
                // The row already moves with the wheel. Attach to it instead of chasing it.
                onTargetChanged: if (mouse.wheeling) snap()
            }
            QuickSpring {
                id: tall; moves: true; quick: true
                target: Launch.action >= 0 ? view.lineHeight : Theme.launcherRow
            }
        }
        // Only the rows in sight exist. The rest are reached by scrolling or with the keyboard.
        ListView {
            id: rows
            anchors.fill: parent
            model: Launch.results.length   // a number, so that the rows stay while typing
            cacheBuffer: 0
            boundsBehavior: Flickable.StopAtBounds
            onMovementStarted: scroll.stop()
            onContentYChanged: if (mouse.following && !scroll.running) Qt.callLater(mouse.followScroll)
            delegate: ResultRow { list: view; width: rows.width }
        }
    }

    // Brings what the keyboard selected into view; the mouse does not, or the rows would run from it.
    property bool byMouse: false
    function reveal() {
        if (byMouse) return;
        mouse.following = false;
        mouse.wheeling = false;
        let start = view.rowTop(Launch.selected);
        let end = start + Theme.launcherRow + (Launch.unfolded === Launch.selected ? view.actionsHeight(Launch.selected) : 0);
        if (Launch.action >= 0) {
            start += Theme.launcherRow + view.lineTop + Launch.action * view.lineHeight;
            end = start + view.lineHeight;
        }
        if (end - start > view.viewHeight - 2 * edges.depth) end = start;   // it does not fit: from its start
        start -= edges.depth;
        end += edges.depth;
        const now = scroll.running ? scroll.target : rows.contentY;
        const near = start < now ? start : end > now + view.viewHeight ? end - view.viewHeight : now;
        const to = Math.max(0, Math.min(view.fullHeight - view.viewHeight, near));
        if (to === rows.contentY && !scroll.running) return;
        if (!scroll.running) { scroll.value = rows.contentY; scroll.velocity = 0; }
        scroll.quick = Launch.keyed;
        scroll.target = to;
        scroll.start();
    }
    QuickSpring {
        id: scroll; moves: true
        onValueChanged: if (running || value === target) rows.contentY = value
    }
    Connections {
        target: Launch
        function onSelectedChanged() { view.reveal(); }
        function onActionChanged() { view.reveal(); }
        function onUnfoldedChanged() { view.reveal(); }
        function onResultsChanged() {
            if (Launch.refreshing) return;
            mouse.following = false;
            mouse.wheeling = false;
            mouse.hoverRow = null;
            scroll.stop();
            rows.contentY = 0;
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: viewport
        enabled: view.active
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property point last: Qt.point(-1, -1)
        property bool following: false
        property bool wheeling: false
        property bool onArrow: false
        property Item hoverRow: null
        function pick(x, y) {
            const point = rows.contentItem.mapFromItem(mouse, x, y);
            const row = rows.itemAt(point.x, point.y);
            if (!row || row.index === undefined) return false;
            const below = point.y - row.y - Theme.launcherRow;
            view.byMouse = true;
            following = true;
            hoverRow = row;
            onArrow = below < 0 && point.x > rows.width - view.arrowWidth - 8 && Launch.canUnfold(row.result);
            Launch.select(row.index, below < 0 || row.index !== Launch.unfolded ? -1
                : Math.min(Math.floor((below - view.lineTop) / view.lineHeight), row.result.lines.length - 1));
            view.byMouse = false;
            return true;
        }
        function followScroll() {
            if (enabled && following && !scroll.running && last.x >= 0 && last.y >= 0 && last.y < height)
                pick(last.x, last.y);
        }
        onWheel: wheel => {
            last = Qt.point(wheel.x, wheel.y);
            following = true;
            wheeling = true;
            scroll.stop();
            followScroll();
            place.snap();
            wheel.accepted = false;
        }
        // Ignore synthetic moves when the panel opens under a stationary pointer.
        onPositionChanged: e => {
            const now = Qt.point(e.x, e.y);
            if (last.x >= 0 && (now.x !== last.x || now.y !== last.y)) {
                wheeling = false;
                pick(e.x, e.y);
            }
            last = now;
        }
        onExited: {
            wheeling = false;
            onArrow = false;
            last = Qt.point(-1, -1);
        }
        onClicked: e => {
            if (!pick(e.x, e.y)) return;
            if (e.button === Qt.LeftButton && !onArrow) {
                Launch.choose((e.modifiers & Qt.ShiftModifier) !== 0, true);
                if (!Launch.open) view.opened();
                return;
            }
            if (Launch.canUnfold(Launch.current)) Cove.tap();
            if (Launch.unfolded === Launch.selected) Launch.fold();
            else Launch.unfold(true);
        }
    }
}
