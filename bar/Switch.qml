import QtQuick
import qs.common

// Shows whether something is on. Only drawn: what it is on handles the click.
Rectangle {
    id: track
    property bool on: false

    implicitWidth: 30
    implicitHeight: 18
    radius: height / 2
    color: Theme.highlight
    Spring { id: slide; target: track.on ? 1 : 0 }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Theme.text
        opacity: Math.max(0, Math.min(1, slide.value))
    }
    Rectangle {
        x: 2 + slide.value * (track.width - width - 4)
        y: 2
        width: 14; height: 14; radius: 7
        color: track.on ? Theme.inverse : Theme.text
    }
}
