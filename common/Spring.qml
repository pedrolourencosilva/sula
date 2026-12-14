import QtQuick

// Moves `value` towards `target` like a spring. Runs only while moving.
FrameAnimation {
    id: spring
    property real target: 0
    property real value: 0
    property real velocity: 0
    property real span: 1   // how far this move goes; the stop margin follows it
    property real stiffness: Theme.springStiffness   // only the shake of a wrong password has others
    property real damping: Theme.springDamping

    function snap() { stop(); velocity = 0; value = target; }

    onTargetChanged: { span = Math.abs(target - value); start(); }
    Component.onCompleted: snap()   // no animation when created
    onTriggered: {
        const steps = 4;   // small steps keep it stable when a frame is late
        const dt = Math.min(frameTime, 0.032) / steps;
        for (let i = 0; i < steps; i++) {
            velocity += (spring.stiffness * (target - value) - spring.damping * velocity) * dt;
            value += velocity * dt;
        }
        // Close enough to stop: 0.2 % of the move, never more than half a pixel.
        // From the move, not the target, so a far target does not end the move early.
        const tiny = Math.min(0.002 * Math.max(1, span), 0.5);
        if (Math.abs(target - value) < tiny && Math.abs(velocity) < tiny * 10) snap();
    }
}
