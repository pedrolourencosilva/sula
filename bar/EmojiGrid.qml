import QtQuick
import qs.common

// The emoji, in the launcher's glass: a grid, and under it the name of the one selected. Only the rows in sight exist.
Item {
    id: grid
    readonly property real cell: width / Emoji.columns
    readonly property int nameHeight: Theme.menuRowHeight
    readonly property var tops: {   // where each row starts, and where the last one ends
        const list = [0];
        for (const row of Emoji.rows) list.push(list[list.length - 1] + (row.count ? Theme.launcherRow : nameHeight));
        return list;
    }
    readonly property real fullHeight: tops[tops.length - 1]
    readonly property real viewHeight: Emoji.results.length === 0 ? Theme.launcherRow : Math.min(Theme.launcherAppRows * Theme.launcherRow, fullHeight)
    readonly property real wanted: viewHeight + (Emoji.results.length === 0 ? 0 : Theme.launcherRow)
    height: wanted
    signal menuWanted(var item, real x, real y)   // paste, and the skin tones: a right click, "more", or holding it down as on macOS (Pedro, 2026-12-24)
    property bool arrowed: false   // the one selected was reached with the keys

    Component.onDestruction: Emoji.forget()

    // Brings what the keyboard selected into view. Not for the mouse: the rows would run from it.
    property bool byMouse: false
    function reveal() {
        if (byMouse) return;
        arrowed = Emoji.keyed;
        const row = Emoji.rowOf(Emoji.selected);
        if (row < 0) return;
        const named = Emoji.rows[row - 1] && !Emoji.rows[row - 1].count;   // with the name of its group
        const start = tops[named ? row - 1 : row] - edges.depth, end = tops[row + 1] + edges.depth;
        const now = scroll.running ? scroll.target : view.contentY;
        const to = Math.max(0, Math.min(fullHeight - viewHeight, start < now ? start : end > now + viewHeight ? end - viewHeight : now));
        if (to === view.contentY && !scroll.running) return;
        if (!scroll.running) { scroll.value = view.contentY; scroll.velocity = 0; }
        scroll.quick = Emoji.keyed;
        scroll.target = to;
        scroll.start();
    }
    QuickSpring { id: scroll; moves: true; onValueChanged: if (running || value === target) view.contentY = value }
    Connections {
        target: Emoji
        function onSelectedChanged() { grid.reveal(); }
        function onOffered() { grid.offer(); }
        function onResultsChanged() { grid.arrowed = false; scroll.stop(); view.contentY = 0; across.snap(); down.snap(); }
    }
    function offer() {   // against its "more"
        const row = Emoji.rowOf(Emoji.selected);
        if (row >= 0) menuWanted(Emoji.current, (Emoji.selected - Emoji.rows[row].from + 0.5) * cell + Theme.launcherRow / 2 - Theme.iconSize / 2, tops[row] - view.contentY + Theme.iconSize);
    }
    Spring { id: edge; moves: true; target: grid.viewHeight }   // moves with the glass

    ListView {
        id: view
        width: parent.width
        height: Math.max(0, edge.value)
        model: Emoji.rows
        cacheBuffer: 0
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        layer.enabled: edges.active
        layer.effect: edges.effect
        ScrollEdges { id: edges; viewport: view; over: mouse; out: 8; onTaken: scroll.stop() }
        onMovementStarted: scroll.stop()

        Rectangle {   // the one selected
            id: chosen
            parent: view.contentItem
            readonly property int row: Emoji.rowOf(Emoji.selected)
            visible: row >= 0
            x: across.value + (grid.cell - width) / 2
            y: down.value
            width: Theme.launcherRow
            height: Theme.launcherRow
            radius: Theme.tileRadius
            color: Theme.highlight
            scale: push.factor
            QuickSpring { id: across; moves: true; target: chosen.row < 0 ? 0 : (Emoji.selected - Emoji.rows[chosen.row].from) * grid.cell; onTargetChanged: quick = Emoji.keyed }
            QuickSpring { id: down; moves: true; target: chosen.row < 0 ? 0 : grid.tops[chosen.row]; onTargetChanged: quick = Emoji.keyed }
            PressSpring { id: push; held: mouse.pressed && mouse.on }
        }
        Rectangle {   // "more", in the corner of the one under the pointer or picked with the arrows
            parent: view.contentItem
            z: 1
            x: chosen.x + chosen.width - width
            y: chosen.y
            width: Theme.iconSize
            height: width
            radius: width / 2
            color: BarTone.popup
            border { width: 1; color: Theme.outline }
            visible: chosen.visible && opacity > 0
            opacity: Math.max(0, Math.min(1, there.value))
            QuickSpring { id: there; target: mouse.containsMouse && mouse.on || grid.arrowed ? 1 : 0; onTargetChanged: quick = Emoji.keyed }
            Icon { anchors.centerIn: parent; size: Theme.smallIconSize; path: Icons.more; color: BarTone.lit(mouse.onDots ? 1 : 0) }
        }
        delegate: Item {
            id: line
            required property var modelData
            width: view.width
            height: modelData.count ? Theme.launcherRow : grid.nameHeight
            Label {
                visible: !line.modelData.count
                x: 8
                height: parent.height
                text: line.modelData.name ?? ""
                color: Theme.dimmed
            }
            Repeater {
                model: line.modelData.count ?? 0
                Label {
                    required property int index
                    readonly property var item: Emoji.results[line.modelData.from + index] ?? null
                    x: index * grid.cell
                    width: grid.cell
                    height: Theme.launcherRow
                    horizontalAlignment: Text.AlignHCenter
                    text: item ? Emoji.shown(item) : ""
                    font.pixelSize: item?.symbol ? Theme.iconSize : Theme.largeIconSize
                }
            }
        }
    }

    Label {
        visible: Emoji.results.length === 0
        x: 8
        height: Theme.launcherRow
        text: "No emoji"
        color: Theme.dimmed
    }
    Item {   // what it is, and what Enter does
        visible: Emoji.current !== null
        y: view.height
        width: parent.width
        height: Theme.launcherRow
        Label {
            x: 8
            width: parent.width - copy.width - 28
            height: parent.height
            text: Emoji.current?.name ?? ""
            elide: Text.ElideRight
        }
        Label {
            id: copy
            anchors { right: parent.right; rightMargin: 8 }
            height: parent.height
            text: "Copy"
            color: Theme.dimmed
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: view
        enabled: Emoji.open
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property point last: Qt.point(-1, -1)
        property bool on: false   // over one of them
        property bool onDots: false
        pressAndHoldInterval: 400
        onPressAndHold: e => { if (e.button === Qt.LeftButton && on) grid.offer(); }
        function pick(x, y) {
            const at = y + view.contentY;
            const row = grid.tops.findIndex((top, i) => at >= top && at < (grid.tops[i + 1] ?? 0));
            const column = Math.floor(x / grid.cell);
            on = row >= 0 && column >= 0 && column < (Emoji.rows[row].count ?? 0);
            const middle = (column + 0.5) * grid.cell + Theme.launcherRow / 2;   // its right side
            onDots = on && x > middle - Theme.iconSize - 2 && at < grid.tops[row] + Theme.iconSize + 2;
            if (!on) return false;
            grid.byMouse = true;
            grid.arrowed = false;
            Emoji.select(Emoji.rows[row].from + column);
            grid.byMouse = false;
            return true;
        }
        onPositionChanged: e => {   // not the ones that come when it opens under the pointer
            if (last.x >= 0 && (e.x !== last.x || e.y !== last.y)) pick(e.x, e.y);
            last = Qt.point(e.x, e.y);
        }
        onWheel: wheel => { scroll.stop(); wheel.accepted = false; }
        onPressed: e => pick(e.x, e.y)
        onExited: last = Qt.point(-1, -1)
        onClicked: e => {
            if (!pick(e.x, e.y)) return;
            if (e.button === Qt.LeftButton && onDots) grid.offer();
            else if (e.button === Qt.LeftButton) Emoji.choose((e.modifiers & Qt.ShiftModifier) !== 0);
            else grid.menuWanted(Emoji.current, e.x, e.y);
        }
    }
}
