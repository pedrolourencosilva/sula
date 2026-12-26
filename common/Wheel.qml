import QtQuick
import QtQuick.Shapes

// The wheel in a field while what was typed waits for an answer (a password). It turns at an even
// pace, a state that lasts and not a change, and comes and goes with the spring. Nothing runs
// while it is hidden. The login screen (system/sddm/Main.qml) draws the same one.
Shape {
    id: wheel
    property bool turning: false
    property color ink: Theme.dimmed

    width: Theme.smallIconSize
    height: width
    opacity: waiting.value
    scale: 0.6 + 0.4 * waiting.value
    visible: opacity > 0.01
    preferredRendererType: Shape.CurveRenderer

    Spring { id: waiting; target: wheel.turning ? 1 : 0 }
    FrameAnimation {
        running: wheel.visible
        onTriggered: wheel.rotation = (wheel.rotation + 360 * frameTime) % 360   // a turn a second
    }
    ShapePath {
        strokeColor: wheel.ink
        strokeWidth: 2
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: wheel.width / 2
            centerY: wheel.height / 2
            radiusX: wheel.width / 2 - 1
            radiusY: radiusX
            startAngle: 0
            sweepAngle: 270
        }
    }
}
