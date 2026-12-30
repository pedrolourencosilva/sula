import QtQuick
import qs.common

// For a line of a list that changes while it is open: a new one fades in, and those that others push aside slide to
// their place. The line shows it, with `offset` and `shown`.
Item {
    id: motion
    required property Item row
    property bool still: true    // the list is open and not moving: opening, the lines only take their place
    property bool fades: false   // the list was already open when the line came
    readonly property real offset: slide.value
    readonly property real shown: Math.max(0, Math.min(1, arrival.value))
    readonly property color fading: Qt.alpha(Theme.text, Theme.dimmed.a + (Theme.disabled.a - Theme.dimmed.a) * shown)   // the ink of one that is gone (ListHold)
    property real lastY: 0
    property bool placed: false

    Component.onCompleted: {
        if (fades) { arrival.value = 0; arrival.start(); }
        Qt.callLater(() => { if (!motion) return; lastY = row.y; placed = true; });
    }
    Connections {
        target: motion.row
        function onYChanged() {
            if (motion.placed && motion.still) {
                slide.value += motion.lastY - motion.row.y;
                slide.span = Math.abs(slide.value);
                slide.start();
            }
            motion.lastY = motion.row.y;
        }
    }
    MenuSpring { id: slide; moves: true; target: 0 }
    MenuSpring { id: arrival; target: 1 }
}
