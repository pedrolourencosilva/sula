import QtQuick

// The red that passes through a field when what was typed in it is refused. It goes with the shake:
// pushed up by a speed, as the shake is, and brought back to nothing by the spring.
Rectangle {
    id: glow
    function flash() { strength.velocity = Theme.refusedSpeed; strength.start(); }

    anchors.fill: parent
    radius: parent.radius
    color: Theme.refused
    opacity: Theme.refusedTint * Math.max(0, Math.min(1, strength.value))
    visible: opacity > 0.002

    Spring { id: strength; target: 0 }
}
