import QtQuick

// The cursor of a field: it comes and goes slowly, and is there at once, and stays, while something is written. As a
// cursorDelegate.
Item {
    id: cursor
    required property TextInput field
    property bool beating: field.activeFocus
    property bool lit: true
    property color tint: Theme.text
    width: 1.5
    function stay() { lit = true; pulse.snap(); if (beat.running) beat.restart(); }

    Rectangle {
        x: cursor.field.text === "" ? -2 : 0   // off the first letter of the hint. The field must not clip while it is empty
        width: parent.width
        height: parent.height
        radius: 1
        color: cursor.tint
        opacity: Math.max(0, Math.min(1, pulse.value))
    }
    Spring { id: pulse; target: cursor.lit ? 1 : 0 }
    Timer {
        id: beat
        interval: Theme.launcherPulse
        repeat: true
        running: cursor.beating
        onTriggered: cursor.lit = !cursor.lit
    }
    Connections {
        target: cursor.field
        function onTextChanged() { cursor.stay(); }
        function onCursorPositionChanged() { cursor.stay(); }
    }
}
