import QtQuick
import qs.common

// Shows a component, and fades from one to the next: the one before stays under it until it has gone. Back to it half
// way, it is the same one, from where it was. With one only, nothing is kept.
Item {
    id: cross
    property Component content: null
    property bool fills: false   // the content is as large as this; else it has its own size
    property bool second: false
    readonly property Loader current: second ? two : one
    readonly property Item item: current.item

    onContentChanged: {
        if (current.sourceComponent === content) return;
        if (!current.item) { current.sourceComponent = content; return; }
        const next = second ? one : two;
        if (next.sourceComponent !== content) next.sourceComponent = content;
        second = !second;
    }

    Slot { id: one }
    Slot { id: two }

    component Slot: Loader {
        id: slot
        readonly property bool here: cross.current === slot
        enabled: here
        z: here ? 1 : 0
        opacity: Math.max(0, Math.min(1, seen.value * 1.6 - 0.6))   // most of the one before goes first: two texts at once cannot be read
        Binding on width { when: cross.fills; value: cross.width }
        Binding on height { when: cross.fills; value: cross.height }
        function empty() { if (!here && !seen.running) sourceComponent = null; }
        Spring { id: seen; stiffness: Theme.closeStiffness; damping: Theme.closeDamping; target: slot.here ? 1 : 0; onRunningChanged: if (!running) Qt.callLater(slot.empty) }
    }
}
