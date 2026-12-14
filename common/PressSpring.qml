import QtQuick

Spring {
    id: push
    required property bool held
    readonly property real factor: 1 - (1 - Theme.pressScale) * value

    target: held ? 1 : 0
    // Give even a press and release between frames an inward velocity.
    onHeldChanged: if (held && value === 0 && velocity === 0) velocity = Math.sqrt(stiffness)
}
