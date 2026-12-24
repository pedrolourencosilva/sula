import QtQuick
import qs.common

// Takes an item out of a list.
Item {
    id: cross
    signal clicked()
    width: Theme.smallIconSize
    height: width
    Icon {
        anchors.centerIn: parent
        size: Theme.smallIconSize
        path: Icons.close
        scale: push.factor
        color: BarTone.lit(lit.value)
    }
    Spring { id: lit; target: mouse.containsMouse ? 1 : 0 }
    PressSpring { id: push; held: mouse.pressed; contentSize: Theme.smallIconSize; symbol: Icons.close }
    MouseArea {
        id: mouse
        anchors { fill: parent; margins: -8 }
        hoverEnabled: true
        onClicked: { Cove.tap(); cross.clicked(); }
    }
}
