import QtQuick
import qs.common
import qs.services

// Takes an item out of a list.
Item {
    id: cross
    signal clicked()
    width: Theme.smallIconSize
    height: width
    // For the arrows (MenuKeys)
    property bool picked: false
    readonly property bool pointed: mouse.containsMouse || picked
    readonly property bool takesKeys: true
    function press() { Cove.tap(); clicked(); }
    PickRing { on: cross.picked; around: cross.width / 2 }
    Icon {
        anchors.centerIn: parent
        size: Theme.smallIconSize
        path: Icons.close
        scale: push.factor
        color: BarTone.lit(lit.value)
    }
    Spring { id: lit; target: cross.pointed ? 1 : 0 }
    PressSpring { id: push; held: mouse.pressed; contentSize: Theme.smallIconSize; symbol: Icons.close }
    MouseArea {
        id: mouse
        anchors { fill: parent; margins: -8 }
        hoverEnabled: true
        onClicked: cross.press()
    }
}
