import QtQuick
import qs.common

// The short line that says that something can be taken by there.
Rectangle {
    property bool upright: false
    property bool lit: false
    property color ink: Theme.paperPopup
    width: upright ? 4 : Theme.barHeight
    height: upright ? Theme.barHeight : 4
    radius: 2
    color: Qt.alpha(ink, Theme.disabled.a + (Theme.dimmed.a - Theme.disabled.a) * Math.max(0, Math.min(1, glow.value)))
    Spring { id: glow; target: lit ? 1 : 0 }
}
