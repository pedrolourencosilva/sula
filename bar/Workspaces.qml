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
                width: dot.modelData.active ? 22 : 8
                height: 8
                radius: 4
                color: dot.modelData.urgent ? Theme.alert
                     : dot.modelData.active ? Theme.text
                     : mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.60)
                     : Qt.rgba(1, 1, 1, 0.32)
                Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                Behavior on color { ColorAnimation { duration: 180 } }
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
