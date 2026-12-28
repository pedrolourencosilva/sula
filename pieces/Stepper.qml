import QtQuick
import qs.common
import qs.services

// A number between two, with a button at each side: less and more. At an end, that button is off.
Row {
    id: stepper
    property int value: 0
    property int least: 1
    property int most: 10
    property real able: 1   // 0 while what it is about is off: dimmed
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
        enabled: by < 0 ? stepper.value > stepper.least : stepper.value < stepper.most
        width: Theme.menuRowHeight - 6
        height: width
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theme.highlight
            opacity: glow.value
            QuickSpring { id: glow; quick: true; target: mouse.containsMouse && end.enabled ? 1 : 0 }
        }
        PressSpring { id: push; held: mouse.pressed; contentSize: Theme.smallIconSize; symbol: end.path }
        Icon { anchors.centerIn: parent; scale: push.factor; path: end.path; size: Theme.smallIconSize; color: BarTone.between(Theme.disabled, Theme.text, (end.by < 0 ? stepper.value > stepper.least : stepper.value < stepper.most) ? stepper.able : 0) }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: stepper.step(end.by) }
    }
    End { path: Icons.minus; by: -1 }
    Label {
        width: Theme.fontSize * 1.6
        height: Theme.menuRowHeight - 6
        horizontalAlignment: Text.AlignHCenter
        text: stepper.value
        color: BarTone.between(Theme.disabled, Theme.text, stepper.able)
    }
    End { path: Icons.plus }
}
