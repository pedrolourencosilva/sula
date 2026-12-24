import QtQuick
import qs.common

// Around what the arrows are on, where a shade alone would hardly show: over a picture or a white button.
Rectangle {
    property bool on: false
    property real around: parent?.radius ?? 0   // the radius of what it goes around
    anchors { fill: parent; margins: -4 }
    radius: around + 4
    color: "transparent"
    border { width: 2; color: Theme.dimmed }
    opacity: ring.value
    visible: opacity > 0.01
    QuickSpring { id: ring; quick: true; target: on ? 1 : 0 }
}
