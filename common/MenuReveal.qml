import QtQuick

// What shows and hides a menu, as macOS does (measured): one asked for with a click is all there at once, and only
// fades as it goes, where it is. One that came by itself comes out and goes back, as the notices.
OpenSpring {
    id: reveal
    property bool asked: true
    stiffness: target > 0 ? Theme.openStiffness : asked ? Theme.fadeStiffness : Theme.closeStiffness
    damping: target > 0 ? Theme.openDamping : asked ? Theme.fadeDamping : Theme.closeDamping
    onTargetChanged: if (asked && target > 0) snap()

    readonly property real shown: Math.max(0, Math.min(1, value))
    function size() { return asked ? (value > 0 ? 1 : 0) : grown(); }
    function glass() { return asked ? shown : veil(); }
    function text() { return asked ? shown : words(); }
}
