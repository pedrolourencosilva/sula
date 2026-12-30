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
    property bool ready: true   // while the list is being read; what is then found is just there
    property bool still: false   // for its lines (RowMotion): it is there, so that a new one comes in and the others make room
    onReadyChanged: { still = false; settle.restart(); Qt.callLater(tall.snap); }
    Component.onCompleted: settle.restart()
    Timer { id: settle; interval: 100; onTriggered: list.still = list.ready }
    property int most: Theme.menuListHeight   // as high as it gets before it scrolls
    width: parent?.width ?? 0
    // Cut inside a line, as in ChoiceList: whole lines looked like all there was. Under its middle, for the words to show through the fade
    readonly property real row: Array.from(lines.children).reduce((least, line) => line.height > 0 ? Math.min(least, line.height) : least, Theme.menuListHeight)
    readonly property real cap: 2 * Math.round(row * (Math.max(1, Math.floor(most / row - 0.8)) + 0.8) / 2)
    readonly property real whole: lines.height <= most ? lines.height : cap
    height: still ? Math.max(0, tall.value) : whole
    MenuSpring { id: tall; moves: true; target: list.whole; onTargetChanged: if (!list.still) Qt.callLater(tall.snap) }
    contentHeight: lines.height
    interactive: contentHeight > whole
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
