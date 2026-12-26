import QtQuick
import qs.common

// The mark of the one chosen in a list, at the end of its line. It keeps its place in the others.
Icon {
    id: tick
    property bool on: false
    path: Icons.check
    opacity: Math.max(0, Math.min(1, fade.value))
    Spring { id: fade; target: tick.on ? 1 : 0 }
}
