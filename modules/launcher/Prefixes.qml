import QtQuick
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// What each first character finds, under the apps until something is written; a click writes it.
Row {
    id: prefixes
    required property bool active
    required property int gap
    required property bool below   // the bar is at the bottom, and these beside it
    readonly property real told: telling.value
    property real seen: 1          // of the apps they are with
    required property bool still   // nothing is seen yet: no motion
    required property real room    // their width
    readonly property real shown: Math.max(0, Math.min(1, below ? 2 * told - 1 : told)) * seen
    MenuSpring { id: telling; target: Launch.query === "" ? 1 : 0; onTargetChanged: if (prefixes.still) snap() }
    visible: shown > 0
    opacity: shown
    height: Theme.launcherRow
    // The first under the icons of the apps, the last up to the edge, and the same space between all
    spacing: Math.max(0, (room - Array.from(children).reduce((sum, item) => sum + item.width, 0)) / (Launch.prefixes.length - 1))
    Repeater {
        model: Launch.prefixes
        Item {
            id: prefix
            required property var modelData
            width: 10 + content.width + 10
            height: Theme.launcherRow
            SelectionBox {
                anchors.fill: parent
                opacity: Math.max(0, Math.min(1, lit.value))
                QuickSpring { id: lit; quick: true; target: touch.containsMouse ? 1 : 0 }
            }
            Item {
                id: content
                anchors.centerIn: parent
                width: label.x + label.implicitWidth
                height: parent.height
                scale: touched.factor
                opacity: touched.shade
                PressSpring { id: touched; held: touch.pressed; heldScale: Theme.menuPressScale }
                Rectangle {
                    id: key
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    height: 20
                    radius: 6
                    color: Theme.highlight
                    Label { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; text: prefix.modelData.key }
                }
                Label {
                    id: label
                    x: Theme.launcherIndent - prefixes.gap - 10   // the first one under the names of the apps
                    height: parent.height
                    text: prefix.modelData.name
                    color: Theme.dimmed
                }
            }
            MouseArea {
                id: touch
                anchors.fill: parent
                enabled: prefixes.active && Launch.query === ""
                hoverEnabled: true
                onClicked: { Cove.tap(); Launch.type(prefix.modelData.key); }
            }
        }
    }
}
