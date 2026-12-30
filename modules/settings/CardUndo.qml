import QtQuick
import qs.common
import qs.services

// A small button in the line of a list: brings back what was just taken out, or what `text` says.
Item {
    id: undo
    property string text: "Undo"
    signal clicked()
    width: word.implicitWidth + 24
    height: Theme.settingsButton
    // For the arrows (MenuKeys)
    property bool picked: false
    readonly property bool pointed: mouse.containsMouse || picked
    readonly property bool takesKeys: true
    function press() { Cove.tap(); clicked(); }

    Rectangle {
        anchors.fill: parent
        radius: Theme.settingsButtonRadius
        color: Theme.settingsTileColor
        scale: push.factor
        opacity: push.shade
        PickRing { on: undo.picked }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theme.highlight
            opacity: lit.value
        }
        Label { id: word; anchors.centerIn: parent; text: undo.text; font.weight: Theme.strongWeight }
    }
    QuickSpring { id: lit; quick: true; target: undo.pointed ? 1 : 0 }
    PressSpring { id: push; held: mouse.pressed; contentSize: undo.width }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: undo.press() }
}
