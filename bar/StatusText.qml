import QtQuick
import qs.common

// A short status ("Connecting…" → "Connected"): the new text rises into place as the old one rises
// away, with the spring, and the room it takes follows. Still when the text does not change.
Item {
    id: status
    property string text: ""
    property color color: Theme.dimmed

    readonly property real rise: Theme.menuRowHeight / 4   // how far the texts travel
    implicitWidth: room.value
    implicitHeight: shown.implicitHeight
    visible: room.value > 0.5

    property string leaving: ""
    property bool ready: false
    Component.onCompleted: { shown.text = text; room.snap(); ready = true; }
    onTextChanged: {
        if (!ready) return;
        leaving = shown.text;
        shown.text = text;
        move.target = 0;
        move.snap();
        move.target = 1;
    }

    // Both words need their full width until the old one has left. The extra room then closes.
    Spring {
        id: room; moves: true
        target: Math.max(shown.implicitWidth, previous.implicitWidth)
        onTargetChanged: if (target > value) snap()
    }
    Spring { id: move; target: 1; onValueChanged: if (value >= 1) status.leaving = "" }

    Label {
        id: shown
        width: parent.width
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        color: status.color
        y: (1 - move.still(1)) * status.rise
        opacity: Math.max(0, Math.min(1, move.value))
    }
    Label {
        id: previous
        visible: status.leaving !== ""
        text: status.leaving
        width: parent.width
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        color: status.color
        y: -move.still(0) * status.rise
        opacity: Math.max(0, 1 - move.value)
    }
}
