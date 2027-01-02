import QtQuick

// Where a password is written: a dot for each character, growing in as it is written and shrinking as it goes, quick enough to keep
// up with the keys, and nothing left of the text once it is hidden. The text itself is there, unseen, spaced as the dots are, so that the cursor, the
// selection, the clicks and the scrolling of a long one stay Qt's.
TextInput {
    id: input
    property bool hidden: true   // false: what is asked may be seen, and shows as text
    property int dot: Theme.passwordDot
    property color ink: Theme.text   // the lock screen's is white with any Material
    readonly property int pitch: Math.round(dot * 1.6)

    clip: length > 0   // empty, the cursor stands just before it (as TextCursor)
    echoMode: hidden ? TextInput.Password : TextInput.Normal
    passwordCharacter: "•"
    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
    verticalAlignment: TextInput.AlignVCenter
    color: hidden ? "transparent" : ink
    selectedTextColor: color
    selectionColor: Theme.highlight
    renderType: TextInput.CurveRendering
    font {
        family: Theme.fontFamily
        pixelSize: Theme.fontSize
        weight: Theme.normalWeight
        variableAxes: TextLine.usual
        letterSpacing: hidden ? pitch - bullet.advanceWidth : 0
    }
    TextMetrics {
        id: bullet
        text: input.passwordCharacter
        font { family: Theme.fontFamily; pixelSize: Theme.fontSize; weight: Theme.normalWeight; variableAxes: TextLine.usual }
    }

    cursorDelegate: Item {
        id: cursor
        property bool lit: true
        width: 1.5
        visible: input.cursorVisible
        opacity: Math.max(0, Math.min(1, pulse.value))
        Rectangle { x: input.length === 0 ? -2 : 0; width: parent.width; height: parent.height; color: input.ink }
        Spring { id: pulse; target: cursor.lit ? 1 : 0 }
        Timer {   // as in the launcher
            id: beat
            interval: Theme.launcherPulse
            repeat: true
            running: cursor.visible
            onTriggered: cursor.lit = !cursor.lit
        }
        Connections {
            target: input
            function onCursorPositionChanged() { cursor.lit = true; pulse.snap(); if (beat.running) beat.restart(); }
        }
    }

    // A count as the model would make every dot anew at each key. They stay once made, at no size.
    onLengthChanged: { while (dots.count < length) dots.append({}); }
    ListModel { id: dots }
    Item {
        // Where the text starts: it moves back when a long password scrolls
        x: { input.cursorRectangle; input.length; return input.positionToRectangle(0).x; }
        height: parent.height
        Repeater {
            model: dots
            Rectangle {
                id: mark
                required property int index
                property bool born: false
                function grow() { born = true; }
                Component.onCompleted: Qt.callLater(mark.grow)   // a spring does not move when created
                QuickSpring { id: size; quick: true; moves: true; target: mark.born && mark.index < input.length ? 1 : 0 }
                x: index * input.pitch + (input.pitch - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                width: input.dot
                height: width
                radius: width / 2
                color: input.ink
                scale: Math.max(0, size.value)
                visible: input.hidden && scale > 0.01
            }
        }
    }
}
