import QtQuick
import qs.common

// A pill that fills up, from 0 to 1. Drag, click or scroll.
Item {
    id: slider
    property real value: 0
    property bool wheels: true   // the wheel moves it
    property bool direct: false   // for now it does not slide to the value: it is there
    property bool active: true   // false = drawn faded
    readonly property bool interacting: mouse.containsMouse || mouse.pressed
    readonly property bool held: mouse.pressed
    signal moved(real value)     // while dragging
    signal settled(real value)   // when let go

    // For the arrows (MenuKeys): left and right move it, Enter is for what has it
    signal pressed()
    property bool picked: false
    readonly property bool takesKeys: true
    function press() { pressed(); }
    function step(by) {
        const next = Math.max(0, Math.min(1, value + by * 0.05));
        moved(next);
        settled(next);
    }

    implicitHeight: 24

    SelectionBox {
        anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
        radius: 7
        opacity: chosen.value
        visible: opacity > 0.01
        QuickSpring { id: chosen; quick: true; target: slider.picked ? 1 : 0 }
    }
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
            target: mouse.down ? mouse.dragAt : slider.value
            // Less than a pixel is just there: a spring that starts redraws every window of the shell, and music moves this all the time.
            onTargetChanged: if (slider.direct || mouse.down || Math.abs(target - value) * track.width < 1) snap()
        }
        // Pressed somewhere else it slides there too: what is still left of the way, over a fill that is under the pointer already.
        // So it follows the hand from the first moment, also on the way.
        Spring { id: behind; moves: true; target: 0 }
        readonly property real shown: Math.max(0, Math.min(1, fill.value + behind.value))
        Spring { id: thickness; moves: true; target: mouse.pressed ? 12 : mouse.containsMouse ? 10 : 8 }

        Rectangle {
            visible: slider.value > 0 || track.shown > 0.001
            width: Math.max(height, parent.width * track.shown)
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
        property bool down: false
        onPressedChanged: if (!pressed) down = false
        function at(x) { return Math.max(0, Math.min(1, x / width)); }
        onPressed: e => {
            const from = track.shown;
            dragAt = at(e.x);
            down = true;
            fill.snap();
            behind.value = Math.abs(from - dragAt) * track.width < 1 ? 0 : from - dragAt;
            behind.velocity = 0;
            if (behind.value !== 0) { behind.span = Math.abs(behind.value); behind.start(); }
            slider.moved(dragAt);
        }
        onPositionChanged: e => { if (pressed) { dragAt = at(e.x); slider.moved(dragAt); } }
        onReleased: e => slider.settled(at(e.x))
        onWheel: e => {
            if (slider.wheels) slider.step(e.angleDelta.y / 120);
            else e.accepted = false;
        }
    }
}
