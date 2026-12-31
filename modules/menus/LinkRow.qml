import QtQuick
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// Wi-Fi or Bluetooth in the control centre: the disc turns it on or off, and the rest opens its list, as do a right click and
// holding, over the disc too.
Item {
    id: link
    property alias icon: disc.icon
    property alias on: disc.on
    property string text: ""
    property string detail: ""
    property real squared: 0   // 1: joined to the bar, the disc is a rounded square, as the buttons under it (Segments)
    signal flipped()
    signal opened()
    implicitHeight: 48
    function show() { Cove.tap(); opened(); }

    Item {
        id: rest
        anchors.fill: parent
        property bool picked: false
        readonly property bool takesKeys: link.enabled
        readonly property bool pointed: mouse.containsMouse && !Menus.keyed && !disc.pointed || picked
        function press() { link.show(); }
        QuickSpring { id: hover; atOnce: true; target: rest.pointed ? 1 : 0 }
        PressSpring { id: push; held: mouse.pressed; heldScale: Theme.menuPressScale }
        SelectionBox {
            id: box
            anchors { fill: parent; margins: 3 }
            radius: Theme.controlTileRadius
            opacity: hover.value * push.shade
            transform: Scale { origin.y: box.height / 2; yScale: push.factor }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: link.show()
            onPressAndHold: link.show()
        }
        Column {
            x: 52
            width: parent.width - x - 34
            anchors.verticalCenter: parent.verticalCenter
            Label { width: parent.width; elide: Text.ElideRight; text: link.text; font.weight: Theme.strongWeight }
            FadeText { width: parent.width; text: link.detail; color: Theme.dimmed }
        }
        Icon {
            anchors { right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter }
            path: Icons.chevronRight
            color: Theme.dimmed
        }
    }
    Disc {
        id: disc
        x: 4
        width: 40; height: parent.height
        holds: true
        round: size / 2 + (Theme.controlTileRadius - size / 2) * link.squared
        onChosen: link.flipped()
        onHeld: link.show()
        MouseArea {   // over its own: a right click and holding open the list
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: link.show()
        }
    }
}
