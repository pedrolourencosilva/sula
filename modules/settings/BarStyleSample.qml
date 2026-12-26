import QtQuick
import qs.common
import qs.common.options
import qs.pieces
import qs.common.state

// The detached and floating styles on the same small screen as the notification position sketches (ScreenSketch: 84 × 50,
// bar 6, the menu 48 wide from x 18): the bar is a plate with a gap around it, or only its items, and the menu stands apart.
Item {
    id: sample
    property bool plate: true
    Rectangle {
        anchors.centerIn: parent
        width: 84; height: 50; radius: 6
        color: Theme.settingsTileColor
        Turned {
            id: drawn
            readonly property bool upright: Place.upright
            Rectangle {
                visible: sample.plate
                x: 4; y: 3; width: parent.width - 8; height: 6; radius: 3
                color: Qt.alpha(Theme.text, 0.35)
            }
            Row {
                x: parent.width - width - 9; y: 4.5
                spacing: 3
                Repeater {
                    model: 3
                    Rectangle { width: 3; height: 3; radius: 1.5; color: Qt.alpha(Theme.text, sample.plate ? 0.6 : 0.35) }
                }
            }
            Rectangle { x: drawn.upright ? 10 : 18; y: 13; width: drawn.upright ? 30 : 48; height: drawn.upright ? 35 : 26; radius: 5; color: Theme.text }
        }
    }
}
