import QtQuick
import qs.common
import qs.services

// A number between two, with a button at each side: less and more. At an end, that button is off, but keeps
// its clicks, as the number does: in the line of a switch they would turn it off.
Row {
    id: stepper
    property int value: 0
    property int least: 1
    property int most: 10
    property bool shown: true   // in the line of a switch: there while that is on. It keeps its room
    enabled: shown
    opacity: Math.max(0, Math.min(1, there.value))
    transform: Translate { x: (1 - there.still(1)) * Theme.menuIndent }   // out of the switch, and back into it
    Spring { id: there; target: stepper.shown ? 1 : 0 }
    signal chosen(int value)
    function step(by) {
        const next = Math.max(least, Math.min(most, value + by));
        if (next === value) return;
        Cove.tap();
        chosen(next);
    }

    component End: Item {
        id: end
        property string path: ""
        property int by: 1
        readonly property bool able: by < 0 ? stepper.value > stepper.least : stepper.value < stepper.most
        width: Theme.menuRowHeight - 6
        height: width
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theme.highlight
            opacity: glow.value
            QuickSpring { id: glow; quick: true; target: mouse.containsMouse && end.able ? 1 : 0 }
        }
        PressSpring { id: push; held: mouse.pressed && end.able; contentSize: Theme.smallIconSize; symbol: end.path }
        Icon { anchors.centerIn: parent; scale: push.factor; opacity: push.shade; path: end.path; size: Theme.smallIconSize; color: end.able ? Theme.text : Theme.disabled }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: stepper.step(end.by) }
    }
    End { path: Icons.minus; by: -1 }
    Label {
        width: Theme.fontSize * 1.6
        height: Theme.menuRowHeight - 6
        horizontalAlignment: Text.AlignHCenter
        text: stepper.value
        MouseArea { anchors.fill: parent }
    }
    End { path: Icons.plus }
}
