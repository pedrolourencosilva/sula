import QtQuick
import qs.options

// Moves `value` towards `target` like a spring. Runs only while moving.
FrameAnimation {
    id: spring
    property real target: 0
    property real value: 0
    property real velocity: 0
    property real span: 1   // how far this move goes; the stop margin follows it
    property real stiffness: Theme.springStiffness   // only the shake of a wrong password has others
    property real damping: Theme.springDamping

    property bool moves: false   // a place, a size or an angle, not a fade: with Reduce motion it is there at once (Pedro, 2026-12-24)

    function snap() { stop(); velocity = 0; value = target; }
    // For one spring that both moves and fades something. With Reduce motion only the fade is left:
    function grown() { return Accessibility.reduceMotion ? (value > 0 ? 1 : 0) : value; }   // a size, from nothing: all of it until it has gone
    function still(rest) { return Accessibility.reduceMotion ? rest : value; }              // a slide or a scale: where it ends
    function veil() { return Accessibility.reduceMotion ? Math.max(0, Math.min(1, value)) : 1; }   // the opacity of what usually only grows

    onTargetChanged: { span = Math.abs(target - value); start(); }
    Component.onCompleted: snap()   // no animation when created
    onTriggered: {
        if (moves && Accessibility.reduceMotion) { velocity = 0; value = target; stop(); return; }   // the value first, for who waits for the end
        const steps = 4;   // small steps keep it stable when a frame is late
        const dt = Math.min(frameTime, 0.032) / steps;
        let speed = velocity, at = value;   // written once below: each write runs all that follows it
        for (let i = 0; i < steps; i++) {
            speed += (spring.stiffness * (target - at) - spring.damping * speed) * dt;
            at += speed * dt;
        }
        velocity = speed;
        value = at;
        // Close enough to stop: 0.2 % of the move, never more than half a pixel.
        // From the move, not the target, so a far target does not end the move early.
        const tiny = Math.min(0.002 * Math.max(1, span), 0.5);
        if (Math.abs(target - value) < tiny && Math.abs(velocity) < tiny * 10) snap();
    }
}
