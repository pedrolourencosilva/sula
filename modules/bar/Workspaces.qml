import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.common
import qs.common.options
import qs.common.state
import qs.services

// One dot per workspace on this screen; the active one stretches into a pill. With those of all the displays (an option), a group for
// each, in the order they stand: the one another display shows is a pill too, dimmed.
Grid {   // one line, or one column on an upright bar
    columns: Place.upright ? 1 : 1000
    id: row
    required property var monitor   // this screen's HyprlandMonitor

    function order(a, b) { return a === b ? 0 : a.x - b.x || a.y - b.y || a.name.localeCompare(b.name); }   // from left to right, then down

    // Those of the other displays: out of their dots, and back, as the option is switched. Otherwise in place at once.
    readonly property bool wanted: ModuleOptions.allWorkspaces
    readonly property bool all: wanted || others.value > 0.01
    readonly property real part: Math.max(0, others.value)
    property bool settled: false
    property bool counted: false
    Spring {
        id: others; moves: true
        target: row.wanted ? 1 : 0
        onTargetChanged: if (!row.settled || !(Arrange.editing || Arrange.tuning)) snap()
        onRunningChanged: {   // the other pieces follow
            if (running === row.counted) return;
            row.counted = running;
            Arrange.resizing += running ? 1 : -1;
        }
    }
    Component.onCompleted: Qt.callLater(() => row.settled = true)
    Component.onDestruction: if (counted) Arrange.resizing--

    readonly property color ink: parent?.barInk ?? Theme.text

    Repeater {
        id: repeater
        model: ScriptModel {   // keeps the dots that stay: a workspace that opens elsewhere does not touch these
            values: Hyprland.workspaces.values
                .filter(w => !w.name.startsWith("special") && w.monitor && (row.all || w.monitor === row.monitor))
                .sort((a, b) => row.order(a.monitor, b.monitor) || (a.id > 0 && b.id > 0 ? a.id - b.id : (b.id > 0) - (a.id > 0) || a.name.localeCompare(b.name)))   // named ones may all share one id: after the numbers, by name
        }

        Item {
            id: dot
            required property var modelData
            required property int index
            readonly property bool here: modelData.monitor === row.monitor
            // Before the first of another display, on top of the 6 between any two
            readonly property real gap: index > 0 && repeater.model.values[index - 1]?.monitor !== modelData.monitor ? 4 * row.part : 0
            readonly property real part: here ? 1 : row.part
            width: Place.upright ? Theme.barHeight : (stretch.value + 6) * part + gap
            height: Place.upright ? (stretch.value + 6) * part + gap : Theme.barHeight
            opacity: Math.min(1, part)

            Rectangle {
                id: shape
                anchors { centerIn: parent; horizontalCenterOffset: Place.upright ? 0 : dot.gap / 2; verticalCenterOffset: Place.upright ? dot.gap / 2 : 0 }
                width: Place.upright ? 8 : stretch.value
                height: Place.upright ? stretch.value : 8
                radius: 4
                scale: (1 + pulse.value) * push.factor * dot.part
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
                    target: dot.modelData.active && dot.here ? row.ink.a
                          : dot.modelData.active || mouse.containsMouse ? Theme.dimmed.a : 0.32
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
