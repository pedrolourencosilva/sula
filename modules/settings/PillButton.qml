import QtQuick
import qs.common

// The one button of a page that stands out: white, in the middle of it.
Item {
    id: pill
    property string text: ""
    property string icon: ""
    property bool waiting: false   // a wheel in place of the icon, and no clicks
    readonly property alias pointer: over
    signal chosen()

    // For the arrows (MenuKeys)
    property bool picked: false
    readonly property bool takesKeys: true
    function press() { if (!waiting) chosen(); }

    width: parent?.width ?? 0
    height: Theme.settingsAction
    Rectangle {
        anchors.centerIn: parent
        width: caption.width + 56
        height: parent.height
        radius: height / 2
        color: Theme.text
        scale: 1 - (1 - Theme.pressScale) * 0.4 * push.still(0)
        opacity: push.shade
        PickRing { on: pill.picked }
        PressSpring { id: push; held: over.pressed && !pill.waiting }
        MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: pill.press() }
        Row {
            id: caption
            anchors.centerIn: parent
            spacing: 8
            Item {
                anchors { verticalCenter: parent.verticalCenter; alignWhenCentered: false }
                width: Theme.smallIconSize
                height: width
                Icon { anchors.verticalCenter: parent.verticalCenter; size: Theme.smallIconSize; path: pill.icon; color: Theme.inverse; opacity: 1 - wheel.opacity }
                Wheel { id: wheel; turning: pill.waiting; ink: Theme.inverse }
            }
            Label { anchors.verticalCenter: parent.verticalCenter; text: pill.text; font.weight: Theme.strongWeight; color: Theme.inverse }
        }
    }
}
