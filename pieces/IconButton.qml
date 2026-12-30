import QtQuick
import qs.common
import qs.services
import qs.common.state

// A round button with a symbol: the controls of what is playing, in its menu and on the desktop.
Item {
    id: button
    property string path: ""
    property int size: Theme.largeIconSize
    property color color: Theme.text
    signal clicked()

    // For the arrows (MenuKeys)
    property bool picked: false
    readonly property bool takesKeys: true
    readonly property bool pointed: buttonMouse.containsMouse && !Menus.keyed || picked
    function press() { Cove.tap(); clicked(); }

    implicitWidth: 36
    implicitHeight: 36

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Theme.highlight
        opacity: hover.value
        QuickSpring { id: hover; quick: true; target: button.pointed ? 1 : 0 }
    }
    PressSpring { id: push; held: buttonMouse.pressed; contentSize: button.size; symbol: button.path }
    Icon {
        anchors.centerIn: parent
        scale: push.factor
        opacity: push.shade
        path: button.path
        size: button.size
        color: button.enabled ? button.color : Theme.disabled
    }
    MouseArea {
        id: buttonMouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: button.press()
    }
}
