import QtQuick
import qs.common
import qs.pieces
import qs.common.state

// The items of a list that is added to and taken from, scrolling when long, so that what adds
// stays in sight.
Flickable {
    id: list
    acceptedButtons: Qt.NoButton   // a press is a click, also just after the wheel
    default property alias content: lines.data
    width: parent?.width ?? 0
    // Cut inside a line, as in ChoiceList: whole lines looked like all there was. Under its middle, for the words to show through the fade
    readonly property real row: Array.from(lines.children).reduce((least, line) => line.height > 0 ? Math.min(least, line.height) : least, Theme.menuListHeight)
    readonly property real cap: 2 * Math.round(row * (Math.max(1, Math.floor(Theme.menuListHeight / row - 0.8)) + 0.8) / 2)
    height: lines.height <= Theme.menuListHeight ? lines.height : cap
    contentHeight: lines.height
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    layer.enabled: edges.active
    layer.textureSize: edges.texture
    layer.effect: edges.effect
    ScrollEdges { id: edges; viewport: list; zoom: Settings.zoom }
    clip: true
    Column {
        id: lines
        width: parent.width
    }
}
