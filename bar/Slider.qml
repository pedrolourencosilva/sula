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
        color: Theme.highlight
        Spring { id: thickness; target: mouse.containsMouse || mouse.pressed ? 10 : 8 }

        Rectangle {
            visible: slider.value > 0
            width: Math.max(height, parent.width * Math.min(1, slider.value))
            height: parent.height
            radius: height / 2
            color: slider.active ? Theme.text : Theme.disabled
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        function at(x) { return Math.max(0, Math.min(1, x / width)); }
        onPressed: e => slider.moved(at(e.x))
        onPositionChanged: e => { if (pressed) slider.moved(at(e.x)); }
        onReleased: e => slider.settled(at(e.x))
        onWheel: e => {
            const value = Math.max(0, Math.min(1, slider.value + e.angleDelta.y / 120 * 0.05));
            slider.moved(value);
            slider.settled(value);
        }
    }
}
