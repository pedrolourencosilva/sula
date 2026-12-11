import QtQuick
import Quickshell.Hyprland
import qs.common

// One dot per workspace on this screen; the active one stretches into a pill.
Row {
    id: row
    required property var monitor   // this screen's HyprlandMonitor

    Repeater {
        model: Hyprland.workspaces.values
            .filter(w => w.id > 0 && w.monitor === row.monitor)
            .sort((a, b) => a.id - b.id)

        Item {
            id: dot
            required property var modelData
            width: shape.width + 6
            height: Theme.barHeight

            Rectangle {
                id: shape
                anchors.centerIn: parent
                width: stretch.value
                height: 8
                radius: 4
                color: dot.modelData.urgent ? Theme.alert
                     : Qt.rgba(1, 1, 1, strength.value)

                Spring { id: stretch; target: dot.modelData.active ? 22 : 8 }
                Spring {
                    id: strength
                    target: dot.modelData.active ? Theme.text.a
                          : mouse.containsMouse ? Theme.dimmed.a : 0.32
                }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: dot.modelData.activate()
            }
        }
    }
}
