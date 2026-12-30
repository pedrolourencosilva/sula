import QtQuick
import qs.common

// The small cross that closes something, or another symbol (MoreButton). Easier to hit than it looks.
Item {
    id: button
    property bool shown: false   // the pointer is over what it closes
    property string symbol: Icons.close
    signal clicked()

    implicitWidth: Theme.iconSize
    implicitHeight: Theme.iconSize
    opacity: Math.max(0, Math.min(1, presence.value))
    Spring { id: presence; target: button.shown ? 1 : 0 }

    Rectangle {
        anchors { fill: parent; margins: -3 }
        radius: height / 2
        color: Theme.highlight
        opacity: lit.value
        QuickSpring { id: lit; quick: true; target: mouse.containsMouse ? 1 : 0 }
    }
    PressSpring { id: push; held: mouse.pressed; contentSize: Theme.smallIconSize; symbol: button.symbol }
    Icon {
        scale: push.factor
        opacity: push.shade
        anchors.centerIn: parent
        size: Theme.smallIconSize
        path: button.symbol
        color: BarTone.lit(lit.value)
    }
    MouseArea {
        id: mouse
        anchors { fill: parent; margins: -6 }
        enabled: button.shown
        hoverEnabled: true
        onClicked: button.clicked()
    }
}
