import QtQuick
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// The top of a list opened from the control centre: back, its name and its switch.
Item {
    id: head
    property string text: ""
    property bool on: false
    signal back()
    signal flipped()
    implicitHeight: Theme.controlBarHeight

    Item {
        id: button
        width: 28; height: 28
        anchors.verticalCenter: parent.verticalCenter
        x: -6
        property bool picked: false
        readonly property bool takesKeys: true
        function press() { Cove.tap(); head.back(); }
        QuickSpring { id: hover; quick: true; target: mouse.containsMouse || button.picked ? 1 : 0 }
        Rectangle { anchors.fill: parent; radius: 9; color: Theme.highlight; opacity: 0.6 + 0.4 * hover.value }
        Icon { anchors.centerIn: parent; path: Icons.chevronRight; rotation: 180 }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: button.press() }
    }
    Label { x: 32; height: parent.height; text: head.text; font.weight: Theme.strongWeight }
    Item {
        anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
        width: toggle.implicitWidth; height: toggle.implicitHeight
        property bool picked: false
        readonly property bool takesKeys: true
        function press() { Cove.toggle(!head.on); head.flipped(); }
        Switch { id: toggle; on: head.on; onFlipped: parent.press() }
        MouseArea { anchors { fill: parent; margins: -6 } onClicked: parent.press() }
    }
}
