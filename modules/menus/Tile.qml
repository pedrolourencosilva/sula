import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services
import qs.common.state

// A button that stays on or off: white when on.
Item {
    id: tile
    property string icon: ""   // a path from Icons
    property string text: ""
    property bool on: false
    signal chosen()

    // For the arrows (MenuKeys)
    property bool picked: false
    readonly property bool takesKeys: true
    readonly property bool pointed: mouse.containsMouse && !Menus.keyed || picked
    function press() { Cove.toggle(!on); chosen(); }

    readonly property real glow: Math.max(0, Math.min(1, lit.value))
    readonly property color ink: Qt.rgba(
        Theme.text.r + (Theme.inverse.r - Theme.text.r) * glow,
        Theme.text.g + (Theme.inverse.g - Theme.text.g) * glow,
        Theme.text.b + (Theme.inverse.b - Theme.text.b) * glow, Theme.text.a)

    Layout.fillWidth: true
    Layout.preferredWidth: 1   // equal shares
    implicitHeight: Theme.tileHeight
    opacity: enabled ? 1 : 0.4

    Spring { id: lit; target: tile.on ? 1 : 0 }
    QuickSpring { id: hover; quick: true; target: tile.pointed ? 1 : 0 }

    Rectangle {
        anchors.fill: parent
        radius: Theme.tileRadius
        color: Theme.highlight
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.tileRadius
        color: Theme.highlight
        opacity: hover.value * (1 - tile.glow)
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.tileRadius
        color: Theme.text
        opacity: tile.glow * (1 - 0.1 * hover.value)
    }
    Rectangle {   // picked with the arrows: on a white one the shade hardly shows
        anchors { fill: parent; margins: -3 }
        radius: Theme.tileRadius + 3
        color: "transparent"
        border { width: 2; color: Theme.dimmed }
        opacity: ring.value
        visible: opacity > 0.01
        QuickSpring { id: ring; quick: true; target: tile.picked ? 1 : 0 }
    }
    Row {
        x: 12
        height: parent.height
        spacing: 9
        PressSpring { id: push; held: mouse.pressed; contentSize: Theme.iconSize; symbol: tile.icon }
        Icon { anchors.verticalCenter: parent.verticalCenter; path: tile.icon; color: tile.ink; scale: push.factor }
        Label { height: parent.height; text: tile.text; color: tile.ink }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: tile.press()
    }
}
