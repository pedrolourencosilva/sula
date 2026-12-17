import QtQuick
import qs.common

// A block that opens something: its icon at the top, its name and what it holds at the bottom. Two or
// more share a row (`across`).
Item {
    id: tile
    required property var view
    property string text: ""
    property string note: ""
    property string icon: ""
    property int across: 1
    property bool usable: true   // false: nothing behind it yet; drawn faded
    property bool open: false     // what it holds is out under it: it stays lit
    signal chosen()

    readonly property bool found: view.found === text
    onFoundChanged: if (found) view.reveal(tile)
    Component.onCompleted: if (found) view.reveal(tile)

    width: ((parent?.width ?? 0) - Theme.settingsTileGap * (across - 1)) / across
    height: Theme.settingsBlock
    enabled: usable
    opacity: usable ? 1 : Theme.disabled.a

    Rectangle {
        anchors.fill: parent
        radius: Theme.menuRadius
        color: Theme.settingsTileColor
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theme.highlight
            opacity: glow.value
            Spring { id: glow; target: mouse.containsMouse || tile.found || tile.open ? 1 : 0 }
        }
    }
    Item {
        anchors.fill: parent
        scale: push.factor
        Icon { x: Theme.settingsInset; y: 14; path: tile.icon }
        Column {
            x: Theme.settingsInset
            width: parent.width - x - 12
            anchors { bottom: parent.bottom; bottomMargin: 12 }
            spacing: 2
            Label { width: parent.width; text: tile.text; font.weight: Theme.strongWeight; elide: Text.ElideRight }
            Label { width: parent.width; text: tile.note; color: Theme.dimmed; elide: Text.ElideRight }
        }
    }
    PressSpring { id: push; held: mouse.pressed; contentSize: tile.width }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            Cove.tap();
            tile.chosen();
        }
    }
}
