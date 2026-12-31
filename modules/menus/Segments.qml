import QtQuick
import qs.common

// Several Discs side by side: in one plate with a thin line between them, or (`loose`, 0 to 1) each on its own disc.
Item {
    id: group
    default property alias parts: line.data
    property real loose: 0
    property real first: 0    // loose: the middle of the first, and from each to the next
    property real pitch: 0
    readonly property var there: Array.from(line.children).filter(one => one.chosen !== undefined && one.visible)
    readonly property real cell: width / Math.max(1, there.length)
    readonly property real start: cell / 2 + (first - cell / 2) * loose
    readonly property real step: cell + (pitch - cell) * loose
    Item { id: line; anchors.fill: parent }
    onThereChanged: arrange()
    onStartChanged: arrange()
    onStepChanged: arrange()
    onHeightChanged: arrange()
    onLooseChanged: arrange()
    function arrange() {
        const wide = Math.min(step, cell + (56 - cell) * loose);
        there.forEach((one, i) => { one.width = wide; one.x = start + i * step - wide / 2; one.height = height; one.seat = loose; });
    }
    Repeater {
        model: Math.max(0, group.there.length - 1)
        Rectangle {
            required property int index
            x: Math.round((index + 1) * group.cell)
            y: Math.round((group.height - height) / 2)
            width: 1; height: Theme.iconSize
            color: Theme.outline
            opacity: 1 - group.loose
        }
    }
}
