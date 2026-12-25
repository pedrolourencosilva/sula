import QtQuick

// What a press does to a button or a symbol: it shrinks while held, and springs back.
Spring {
    id: push
    required property bool held
    property real heldScale: Theme.pressScale
    property real contentSize: Theme.largeIconSize
    property string symbol: ""
    readonly property real inkWeight: symbol === "" ? 1
        : Math.max(1 / Theme.pressInkLimit, Math.min(Theme.pressInkLimit, Icons.pressWeight(symbol)))
    // Keep the edge travel similar across sizes; cap the scale change for tiny marks.
    readonly property real shrink: (1 - heldScale) * Theme.largeIconSize
        * inkWeight / Math.max(Theme.smallIconSize, contentSize)
    readonly property real factor: 1 - shrink * value

    target: held ? 1 : 0
    // Give even a press and release between frames an inward velocity.
    onHeldChanged: if (held && value === 0 && velocity === 0) velocity = Math.sqrt(stiffness)
}
