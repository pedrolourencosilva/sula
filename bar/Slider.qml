import QtQuick
import qs.common

// A pill that fills up, from 0 to 1. Drag, click or scroll.
Item {
    id: slider
    property real value: 0
    property bool active: true   // false = drawn faded
    readonly property bool interacting: mouse.containsMouse || mouse.pressed
    readonly property bool held: mouse.pressed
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
        // Snap after the target has changed so the fill stays under the pointer while held.
        // The wheel and external changes still move the fill with the spring.
        Spring {
            id: fill; moves: true
            target: mouse.pressed ? mouse.dragAt : slider.value
            onTargetChanged: if (mouse.pressed) snap()
        }
        Spring { id: thickness; moves: true; target: mouse.pressed ? 12 : mouse.containsMouse ? 10 : 8 }

        Rectangle {
            visible: slider.value > 0 || fill.value > 0.001
            width: Math.max(height, parent.width * Math.min(1, fill.value))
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
