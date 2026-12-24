import QtQuick
import qs.common

// A layout's letters in the outline of a key. New letters fade in as the old ones go, and the key follows their width.
Item {
    id: cap
    property string text: ""
    property color color: Theme.text

    property string leaving: ""
    property bool ready: false
    Component.onCompleted: { now.text = text; room.snap(); ready = true; }
    onTextChanged: {
        if (!ready || text === now.text) return;
        leaving = now.text;
        now.text = text;
        turn.value = 0;
        turn.velocity = 0;
        turn.start();
    }
    Spring { id: turn; target: 1; onRunningChanged: if (!running) cap.leaving = "" }
    Spring { id: room; moves: true; target: Math.max(Theme.menuIndent, Math.ceil(now.implicitWidth) + 10) }

    implicitWidth: Math.ceil(room.value)
    implicitHeight: Theme.fontSize + 7

    Rectangle {
        anchors.fill: parent
        radius: 5
        color: "transparent"
        border { width: 1.5; color: Qt.alpha(cap.color, 0.75 * cap.color.a) }
    }
    Label {
        id: now
        anchors.centerIn: parent
        color: cap.color
        font.weight: Theme.strongWeight
        opacity: Math.max(0, Math.min(1, 2 * turn.value - 1))
    }
    Label {
        anchors.centerIn: parent
        visible: cap.leaving !== ""
        text: cap.leaving
        color: cap.color
        font.weight: Theme.strongWeight
        opacity: Math.max(0, 1 - 2 * turn.value)
    }
}
