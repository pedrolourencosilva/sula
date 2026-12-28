import QtQuick
import qs.common

// Shows whether something is on. Only drawn: what it is on handles the click.
Rectangle {
    id: track
    property bool on: false
    property color activeColor: Theme.text
    readonly property real progress: Math.max(0, Math.min(1, slide.value))

    implicitWidth: 30
    implicitHeight: 18
    radius: height / 2
    color: Theme.highlight
    border { width: Theme.strong ? 1 : 0; color: Theme.dimmed }   // Increase contrast: off, it is lost on the menu without it
    Spring { id: slide; moves: true; damping: Theme.switchDamping; target: track.on ? 1 : 0 }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: track.activeColor
        opacity: track.progress
    }
    Rectangle {
        x: 2 + slide.value * (track.width - width - 4)
        y: 2
        width: 14; height: 14; radius: 7
        color: Qt.alpha(BarTone.mix(Theme.text, Theme.inverse, track.progress),
            Theme.text.a + (Theme.inverse.a - Theme.text.a) * track.progress)
    }
}
