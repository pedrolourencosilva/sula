import QtQuick
import qs.common

// The light of a widget under the pointer: over all of it, as a cover hides the plate, and as far as the line between two of them.
Rectangle {
    id: light
    required property var plate    // the one it is in
    required property var part     // and which of it
    property bool on: false
    readonly property int more: Theme.widgetGap / 2
    readonly property bool toLeft: part.x > 0
    readonly property bool toRight: part.x + part.width < plate.columns
    readonly property bool toTop: part.y > 0
    readonly property bool toBottom: part.y + part.height < plate.rows
    anchors { fill: parent; leftMargin: toLeft ? -more : 0; rightMargin: toRight ? -more : 0; topMargin: toTop ? -more : 0; bottomMargin: toBottom ? -more : 0 }
    topLeftRadius: toLeft || toTop ? 0 : Theme.menuRadius
    topRightRadius: toRight || toTop ? 0 : Theme.menuRadius
    bottomLeftRadius: toLeft || toBottom ? 0 : Theme.menuRadius
    bottomRightRadius: toRight || toBottom ? 0 : Theme.menuRadius
    color: Theme.highlight
    opacity: lit.value
    visible: opacity > 0
    QuickSpring { id: lit; quick: true; target: light.on ? 1 : 0 }
}
