import QtQuick
import qs.common

// Several Discs side by side: in one plate with a thin line between them, or (`loose`, 0 to 1) each on a button of its own, all as wide.
Item {
    id: group
    default property alias parts: line.data
    property real loose: 0
    property real inset: 0    // loose: where the first starts, how wide each is, and from one to the next
    property real wide: 32
    readonly property real tall: 36
    property real space: 6
    readonly property var there: Array.from(line.children).filter(one => one.chosen !== undefined && one.visible)
    readonly property real cell: width / Math.max(1, there.length)
    readonly property real start: cell / 2 + (inset + wide / 2 - cell / 2) * loose
    readonly property real step: cell + (wide + space - cell) * loose
    Item { id: line; anchors.fill: parent }
    onThereChanged: arrange()
    onStartChanged: arrange()
    onStepChanged: arrange()
    onHeightChanged: arrange()
    onLooseChanged: arrange()
    onWideChanged: arrange()
    function arrange() {
        const mix = (a, b) => a + (b - a) * loose, area = mix(cell, wide + space);
        there.forEach((one, i) => {
            one.width = area; one.x = start + i * step - area / 2; one.height = height;
            one.seat = loose; one.wide = mix(one.size, wide); one.tall = mix(one.size, tall); one.round = mix(one.size / 2, Theme.controlTileRadius);
        });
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
