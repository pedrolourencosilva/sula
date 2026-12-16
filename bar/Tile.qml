import QtQuick
import QtQuick.Layouts
import qs.common

// A button that stays on or off: white when on.
Item {
    id: tile
    property string icon: ""   // a path from Icons
    property string text: ""
    property bool on: false
    signal chosen()

    readonly property real glow: Math.max(0, Math.min(1, lit.value))
    readonly property var glass: Ink.of(tile)
    readonly property color ink: Qt.rgba(
        glass.text.r + (glass.inverse.r - glass.text.r) * glow,
        glass.text.g + (glass.inverse.g - glass.text.g) * glow,
        glass.text.b + (glass.inverse.b - glass.text.b) * glow, glass.text.a)

    Layout.fillWidth: true
    Layout.preferredWidth: 1   // equal shares
    implicitHeight: Theme.tileHeight
    opacity: enabled ? 1 : 0.4

    Spring { id: lit; target: tile.on ? 1 : 0 }
    Spring { id: hover; target: mouse.containsMouse ? 1 : 0 }

    Rectangle {
        anchors.fill: parent
        radius: Theme.tileRadius
        color: glass.highlight
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.tileRadius
        color: glass.highlight
        opacity: hover.value * (1 - tile.glow)
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.tileRadius
        color: glass.text
        opacity: tile.glow * (1 - 0.1 * hover.value)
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
        onClicked: { Cove.toggle(!tile.on); tile.chosen(); }
    }
}
