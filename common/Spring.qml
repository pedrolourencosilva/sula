import QtQuick

// Moves `value` towards `target` like a spring. Runs only while moving.
FrameAnimation {
    id: spring
    property real target: 0
    property real value: 0
    property real velocity: 0

    function snap() { stop(); velocity = 0; value = target; }

    onTargetChanged: start()
    Component.onCompleted: snap()   // no animation when created
    onTriggered: {
        const steps = 4;   // small steps keep it stable when a frame is late
        const dt = Math.min(frameTime, 0.032) / steps;
        for (let i = 0; i < steps; i++) {
            velocity += (Theme.springStiffness * (target - value) - Theme.springDamping * velocity) * dt;
            value += velocity * dt;
        }
        const tiny = 0.002 * Math.max(1, Math.abs(target));
        if (Math.abs(target - value) < tiny && Math.abs(velocity) < tiny * 10) snap();
    }
}
