import QtQuick
import qs.common
import qs.pieces
import qs.services

// Takes an item out of a list, or does what `tip` says.
Item {
    id: cross
    signal clicked()
    property alias tip: label.text
    width: Theme.smallIconSize
    height: width
    // For the arrows (MenuKeys)
    property bool picked: false
    readonly property bool pointed: mouse.containsMouse || picked
    readonly property bool takesKeys: true
    function press() { label.hover(false); Cove.tap(); clicked(); }
    onPointedChanged: label.hover(pointed)
    Tip { id: label; item: cross; side: "top" }   // under it, whatever the side of the bar
    PickRing { on: cross.picked; around: cross.width / 2 }
    Icon {
        anchors.centerIn: parent
        size: Theme.smallIconSize
        path: Icons.close
        scale: push.factor
        opacity: push.shade
        color: BarTone.lit(lit.value)
    }
    QuickSpring { id: lit; quick: true; target: cross.pointed ? 1 : 0 }
    PressSpring { id: push; held: mouse.pressed; contentSize: Theme.smallIconSize; symbol: Icons.close }
    MouseArea {
        id: mouse
        anchors { fill: parent; margins: -8 }
        hoverEnabled: true
        onClicked: cross.press()
    }
}
