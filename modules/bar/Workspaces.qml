import QtQuick
import Quickshell.Hyprland
import qs.common
import qs.services

// One dot per workspace on this screen; the active one stretches into a pill.
Grid {   // one line, or one column on an upright bar
    columns: Place.upright ? 1 : 1000
    id: row
    required property var monitor   // this screen's HyprlandMonitor

    readonly property color ink: parent?.barInk ?? Theme.text

    Repeater {
        id: repeater
        model: Hyprland.workspaces.values
            .filter(w => !w.name.startsWith("special") && w.monitor === row.monitor)
            .sort((a, b) => a.id > 0 && b.id > 0 ? a.id - b.id : (b.id > 0) - (a.id > 0) || a.name.localeCompare(b.name))   // named ones may all share one id: after the numbers, by name

        Item {
            id: dot
            required property var modelData
            required property int index
            width: Place.upright ? Theme.barHeight : stretch.value + 6
            height: Place.upright ? stretch.value + 6 : Theme.barHeight

            Rectangle {
                id: shape
                anchors.centerIn: parent
                width: Place.upright ? 8 : stretch.value
                height: Place.upright ? stretch.value : 8
                radius: 4
                scale: (1 + pulse.value) * push.factor
                PressSpring { id: push; held: mouse.pressed; contentSize: stretch.value }
                color: dot.modelData.urgent ? BarTone.alert(row.ink)
                     : Qt.alpha(row.ink, strength.value)

                // Urgent is not only red: the dot swells once when it turns urgent.
                Spring { id: pulse }
                Connections {
                    target: dot.modelData
                    function onUrgentChanged() { if (dot.modelData.urgent) { pulse.velocity = 5; pulse.start(); } }
                }
                Spring { id: stretch; moves: true; target: dot.modelData.active ? 22 : 8 }
                Spring {
                    id: strength
                    target: dot.modelData.active ? row.ink.a
                          : mouse.containsMouse ? Theme.dimmed.a : 0.32
                }
            }

            MouseArea {
                id: mouse
                // The dots touch, so only the first and the last can be wider to click: outwards.
                readonly property int before: dot.index === 0 ? -6 : 0
                readonly property int after: dot.index === repeater.count - 1 ? -6 : 0
                anchors { fill: parent; leftMargin: Place.upright ? 0 : before; rightMargin: Place.upright ? 0 : after; topMargin: Place.upright ? before : 0; bottomMargin: Place.upright ? after : 0 }
                hoverEnabled: true
                onClicked: { Cove.tap(); dot.modelData.activate(); }
            }
        }
    }
}
