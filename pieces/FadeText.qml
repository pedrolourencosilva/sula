import QtQuick
import qs.common

// A line of text that fades into the next one: the old one goes first, so that the two never mix.
Item {
    id: fade
    property string text: ""
    property alias font: now.font
    readonly property alias truncated: now.truncated
    property color color: Theme.text
    property string former: ""
    property bool ready: false
    implicitWidth: now.implicitWidth
    implicitHeight: now.implicitHeight

    Component.onCompleted: { now.text = text; ready = true; }
    onTextChanged: {
        if (!ready || text === now.text) return;
        const at = Math.max(0, Math.min(1, turn.value));
        // Changed again on the way, it goes on from what is seen: the new one, partly there, goes out from where it is,
        // and the old one, still going, goes on, or comes back if it is the one asked for.
        if (at > 0.5 || text === former) {
            former = at > 0.5 ? now.text : "";
            turn.value = 1 - at;
            turn.velocity = 0;
        }
        now.text = text;
        turn.start();
    }
    Spring { id: turn; target: 1; onRunningChanged: if (!running) fade.former = "" }
    Label {
        id: now
        width: parent.width
        elide: Text.ElideRight
        color: fade.color
        opacity: Math.max(0, Math.min(1, 2 * turn.value - 1))
    }
    Label {
        visible: fade.former !== ""
        width: parent.width
        text: fade.former
        font { pixelSize: now.font.pixelSize; weight: now.font.weight; features: now.font.features }
        elide: Text.ElideRight
        color: fade.color
        opacity: Math.max(0, 1 - 2 * turn.value)
    }
}
