import QtQuick
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// Back to the control centre, in the place of the symbol of the first line of a list opened from there.
Item {
    id: button
    signal back()
    property bool picked: false
    readonly property bool takesKeys: true
    function press() { Cove.tap(); back(); }
    implicitWidth: Theme.iconSize
    implicitHeight: Theme.iconSize
    QuickSpring { id: hover; quick: true; target: mouse.containsMouse && !Menus.keyed || button.picked ? 1 : 0 }
    Rectangle {   // from where the boxes of the lines start, and short of the one beside it
        id: plate
        x: -8; y: (parent.height - height) / 2
        width: Theme.iconSize + 8; height: Theme.menuRowHeight
        radius: 7
        color: Theme.highlight
        opacity: 0.6 + 0.4 * hover.value
    }
    PressSpring { id: push; held: mouse.pressed; contentSize: Theme.iconSize; symbol: Icons.chevronRight }
    Icon { anchors.centerIn: plate; path: Icons.chevronRight; rotation: 180; scale: push.factor; opacity: push.shade }
    MouseArea { id: mouse; anchors.fill: plate; hoverEnabled: true; onClicked: button.press() }
}
