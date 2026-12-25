import QtQuick
import qs.common
import qs.services

// Goes inside something that can be thrown out to the right, as large as it: with the mouse, with two fingers on
// the touchpad, or by calling throwOut(). What shows has to move by `offset`.
Item {
    id: swipe
    property bool out: false   // on its way, it does not come back
    readonly property real offset: Math.max(0, spring.value)
    readonly property real fade: width > 0 ? Math.max(0, 1 - offset / width) : 1
    signal thrown()   // nearly out

    onOutChanged: if (out) Cove.tap()
    function throwOut() { out = true; }
    function hold(value) {   // follows the hand
        spring.stop();
        spring.value = Math.max(0, value);
    }
    function release(speed) {
        if (out) return;
        spring.velocity = speed;
        if (offset > width * 0.35 || (offset > 12 && speed > 600)) out = true;
        else spring.start();
    }

    Spring {
        id: spring; moves: true
        property bool told: false
        target: swipe.out ? swipe.width : 0
        onValueChanged: {
            if (!swipe.out || told || value < swipe.width * 0.6) return;
            told = true;
            swipe.thrown();
        }
    }
    DragHandler {
        id: drag
        property real from: 0
        property real speed: 0
        parent: swipe.parent   // on top, it would take the clicks
        target: null
        yAxis.enabled: false
        enabled: !swipe.out
        onActiveChanged: {
            if (active) from = spring.value;
            else swipe.release(speed);
        }
        onActiveTranslationChanged: {
            if (!active) return;
            speed = centroid.velocity.x;
            swipe.hold(from + activeTranslation.x);
        }
    }
    WheelHandler {
        parent: swipe.parent
        target: null
        orientation: Qt.Horizontal
        enabled: !swipe.out
        onWheel: e => {
            const step = e.pixelDelta.x || e.angleDelta.x / 4;
            if (Math.abs(e.angleDelta.x) <= Math.abs(e.angleDelta.y)) return;
            swipe.hold(spring.value + step);
            rest.restart();
        }
    }
    Timer { id: rest; interval: 120; onTriggered: swipe.release(0) }
}
