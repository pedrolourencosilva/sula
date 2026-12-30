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
        spring.follow(spring.value);
    }
    function release() {   // it goes on with the speed of the hand, and that says where: out, or back to its place
        rest.stop();
        if (out) return;
        const speed = spring.speed();
        spring.velocity = speed;
        if (speed > -600 && offset > width * 0.35 || offset > 12 && speed > 600) out = true;
        else spring.start();
    }

    HandSpring {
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
        parent: swipe.parent   // on top, it would take the clicks
        target: null
        yAxis.enabled: false
        enabled: !swipe.out
        onActiveChanged: {
            if (active) from = spring.value;
            else swipe.release();
        }
        onActiveTranslationChanged: {
            if (active) swipe.hold(from + activeTranslation.x);
        }
    }
    WheelHandler {   // no `parent`: Qt falls (ScrollGlide)
        property point sum   // of these fingers, until it is plain that they go sideways and do not scroll the list
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad   // else only the wheel of a mouse
        orientation: Qt.Horizontal
        enabled: !swipe.out
        blocking: rest.running
        onWheel: e => {
            if (e.phase === Qt.ScrollEnd) {
                sum = Qt.point(0, 0);
                if (rest.running) swipe.release();
                return;
            }
            const step = e.pixelDelta.x || e.angleDelta.x / 4;
            if (!rest.running) {
                sum = Qt.point(sum.x + step, sum.y + (e.pixelDelta.y || e.angleDelta.y / 4));
                if (Math.abs(sum.x) < 8 || Math.abs(sum.x) < 2 * Math.abs(sum.y)) return;
                sum = Qt.point(0, 0);
            }
            swipe.hold(spring.value + step);
            rest.interval = e.phase === Qt.NoScrollPhase ? 120 : 1000;
            rest.restart();
        }
    }
    Timer { id: rest; onTriggered: swipe.release() }   // for what does not say that the fingers left
}
