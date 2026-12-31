import QtQuick
import qs.common

// Several Discs side by side in one group, with a thin line between them.
Item {
    id: group
    default property alias parts: line.data
    readonly property var there: Array.from(line.children).filter(one => one.chosen !== undefined && one.visible)
    readonly property real cell: width / Math.max(1, there.length)
    Item {
        id: line
        anchors.fill: parent
    }
    onThereChanged: arrange()
    onCellChanged: arrange()
    onHeightChanged: arrange()
    function arrange() { there.forEach((one, i) => { one.x = i * cell; one.width = cell; one.height = height; }); }
    Repeater {
        model: Math.max(0, group.there.length - 1)
        Rectangle {
            required property int index
            x: Math.round((index + 1) * group.cell)
            y: Math.round((group.height - height) / 2)
            width: 1; height: Theme.iconSize
            color: Theme.outline
        }
    }
}
