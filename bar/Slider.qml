import QtQuick
import qs.common

// A pill that fills up, from 0 to 1. Drag, click or scroll.
Item {
    id: slider
    property real value: 0
    property bool active: true   // false = drawn faded
    signal moved(real value)     // while dragging
    signal settled(real value)   // when let go

    implicitHeight: 24

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: thickness.value
        radius: height / 2
        color: Ink.of(this).highlight
        // The fill follows the value with a spring when it jumps (a click, the wheel, another
        // app); while dragging it stays under the finger, with no delay.
        Spring { id: fill; target: mouse.pressed ? mouse.dragAt : slider.value }
        Connections {
            target: mouse
            function onDragAtChanged() { fill.snap(); }
        }
        Spring { id: thickness; target: mouse.pressed ? 12 : mouse.containsMouse ? 10 : 8 }

        Rectangle {
            visible: slider.value > 0 || fill.value > 0.001
            width: Math.max(height, parent.width * Math.min(1, fill.value))
            height: parent.height
            radius: height / 2
            color: slider.active ? Ink.of(this).text : Ink.of(this).disabled
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        property real dragAt: 0   // where the finger is, while it is down
        function at(x) { return Math.max(0, Math.min(1, x / width)); }
        onPressed: e => { dragAt = at(e.x); slider.moved(dragAt); }
        onPositionChanged: e => { if (pressed) { dragAt = at(e.x); slider.moved(dragAt); } }
        onReleased: e => slider.settled(at(e.x))
        onWheel: e => {
            const value = Math.max(0, Math.min(1, slider.value + e.angleDelta.y / 120 * 0.05));
            slider.moved(value);
            slider.settled(value);
        }
    }
}
