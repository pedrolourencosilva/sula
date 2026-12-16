import QtQuick
import qs.common

// The small cross that closes something. Easier to hit than it looks.
Item {
    id: button
    property bool shown: false   // the pointer is over what it closes
    signal clicked()

    implicitWidth: Theme.iconSize
    implicitHeight: Theme.iconSize
    opacity: Math.max(0, Math.min(1, presence.value))
    Spring { id: presence; target: button.shown ? 1 : 0 }

    Rectangle {
        anchors { fill: parent; margins: -3 }
        radius: height / 2
        color: Ink.of(this).highlight
        opacity: lit.value
        Spring { id: lit; target: mouse.containsMouse ? 1 : 0 }
    }
    PressSpring { id: push; held: mouse.pressed; contentSize: Theme.smallIconSize; symbol: Icons.close }
    Icon {
        scale: push.factor
        anchors.centerIn: parent
        size: Theme.smallIconSize
        path: Icons.close
        color: mouse.containsMouse ? Ink.of(this).text : Ink.of(this).dimmed
    }
    MouseArea {
        id: mouse
        anchors { fill: parent; margins: -6 }
        enabled: button.shown
        hoverEnabled: true
        onClicked: button.clicked()
    }
}
