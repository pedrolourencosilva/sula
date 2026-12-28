import QtQuick
import qs.common
import qs.pieces
import qs.common.state

// The shortcuts, in the launcher's glass: all in sight, in two columns by group. Each column is only as wide as its longest line, so
// that the eye has little way to go from a name to its keys. With a wide font or long keys that do not fit in two, there is one, which scrolls.
Item {
    id: sheet
    property real room: 0   // the most there is for it
    readonly property int pad: 8
    readonly property int gap: Theme.settingsMargin   // between the columns, at least
    readonly property int apart: Theme.settingsTileGap     // between a name and its keys, at least, and between groups
    readonly property var columns: {
        const all = Cheatsheet.groups;
        const high = groups => groups.reduce((sum, group) => sum + (group.lines.length + 1) * Theme.menuRowHeight, Math.max(0, groups.length - 1) * apart);
        const one = [measured(all)];
        if (all.length < 2) return one;
        let best = 1;
        for (let i = 2; i < all.length; i++)
            if (Math.max(high(all.slice(0, i)), high(all.slice(i))) < Math.max(high(all.slice(0, best)), high(all.slice(best)))) best = i;
        const two = [measured(all.slice(0, best)), measured(all.slice(best))];
        return two[0].wide + two[1].wide + gap + 2 * pad <= width ? two : one;
    }
    function measured(groups) {
        const lines = [].concat(...groups.map(group => group.lines));
        return { groups: groups, wide: Math.max(0, ...lines.map(line => Math.ceil(font.advanceWidth(line.name)) + apart + Math.ceil(font.advanceWidth(line.keys)))) };
    }
    FontMetrics { id: font; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; font.weight: Theme.normalWeight }

    readonly property bool empty: Cheatsheet.groups.length === 0
    readonly property real viewHeight: empty ? Theme.launcherRow : Math.min(room, body.height)
    readonly property real wanted: viewHeight
    height: wanted
    Component.onDestruction: Cheatsheet.forget()

    Connections {
        target: Cheatsheet
        function onQueryChanged() { scroll.stop(); view.contentY = 0; }
        function onScrolled(step) {
            const now = scroll.running ? scroll.target : view.contentY;
            const to = Math.max(0, Math.min(view.contentHeight - view.height, now + step * 2 * Theme.menuRowHeight));
            if (to === now) return;
            if (!scroll.running) { scroll.value = view.contentY; scroll.velocity = 0; }
            scroll.target = to;
            scroll.start();
        }
    }
    QuickSpring { id: scroll; moves: true; quick: true; onValueChanged: if (running || value === target) view.contentY = value }
    Spring { id: edge; moves: true; target: sheet.viewHeight }   // moves with the glass

    Flickable {
        id: view
        width: parent.width
        height: Math.max(0, edge.value)
        contentHeight: body.height
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        layer.enabled: edges.active
        layer.effect: edges.effect
        ScrollEdges { id: edges; viewport: view; out: 8; onTaken: scroll.stop() }
        onMovementStarted: scroll.stop()

        Row {
            id: body
            x: sheet.pad
            // What is left over goes between the columns
            spacing: sheet.columns.length < 2 ? 0 : view.width - 2 * sheet.pad - sheet.columns[0].wide - sheet.columns[1].wide
            Repeater {
                model: sheet.columns
                Column {
                    id: column
                    required property var modelData
                    width: modelData.wide
                    spacing: sheet.apart
                    Repeater {
                        model: column.modelData.groups
                        Column {
                            id: group
                            required property var modelData
                            width: column.width
                            Label { height: Theme.menuRowHeight; text: group.modelData.name; color: Theme.dimmed }
                            Repeater {
                                model: group.modelData.lines
                                Item {
                                    id: line
                                    required property var modelData
                                    width: column.width
                                    height: Theme.menuRowHeight
                                    Label { height: parent.height; text: line.modelData.name }
                                    Label { anchors.right: parent.right; height: parent.height; text: line.modelData.keys; color: Theme.dimmed }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Label {
        visible: sheet.empty
        x: sheet.pad
        height: Theme.launcherRow
        text: "No results"
        color: Theme.dimmed
    }
}
