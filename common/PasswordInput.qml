import QtQuick

// Where a password is written: a dot for each character, growing in as it is written and shrinking
// as it goes. The text itself is there, unseen, spaced as the dots are, so that the cursor, the
// selection, the clicks and the scrolling of a long one stay Qt's.
TextInput {
    id: input
    property bool hidden: true   // false: what is asked may be seen, and shows as text
    readonly property int pitch: Math.round(Theme.passwordDot * 1.6)

    clip: length > 0   // empty, the cursor stands just before it (as TextCursor)
    echoMode: hidden ? TextInput.Password : TextInput.Normal
    passwordCharacter: "•"
    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
    verticalAlignment: TextInput.AlignVCenter
    // Shown, the text fades in while the dots shrink away. Hidden, the field holds bullets at once, so
    // a copy of the text fades out in its place while the dots grow; it is emptied as soon as it is gone.
    color: hidden ? "transparent" : Qt.alpha(Theme.text, Math.max(0, Math.min(1, seen.value)))
    Spring { id: seen; target: input.hidden ? 0 : 1; onValueChanged: if (input.hidden && value < 0.01) leaving.text = "" }
    onHiddenChanged: { leaving.text = hidden ? text : ""; Qt.callLater(input.slideCursor); }
    onCursorRectangleChanged: {
        if (!hidden) leaving.x = positionToRectangle(0).x;
        if (hidden === settled) cursorX = cursorRectangle.x;
    }

    // Dots and letters have other widths: the cursor slides between its two places. Only then, as
    // one that slides after what is written feels late. Until the new place is known it keeps the old.
    property bool settled: true    // the `hidden` that cursorX belongs to
    property real cursorX: 0
    readonly property real cursorShift: (hidden === settled ? 0 : cursorX - cursorRectangle.x) + slide.value
    Spring { id: slide; moves: true; target: 0 }
    function slideCursor() {
        if (hidden === settled) return;
        slide.value = cursorShift;
        slide.span = Math.abs(slide.value);
        settled = hidden;
        cursorX = cursorRectangle.x;
        slide.start();
    }
    Text {
        id: leaving
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        renderType: Text.CurveRendering
        color: Theme.text
        opacity: Math.max(0, Math.min(1, seen.value))
        visible: text !== ""
        font { family: Theme.fontFamily; pixelSize: Theme.fontSize; weight: Theme.normalWeight; variableAxes: TextLine.usual }
    }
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
        Rectangle { x: input.cursorShift + (input.length === 0 ? -2 : 0); width: parent.width; height: parent.height; color: Theme.text }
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
            function onCursorPositionChanged() { cursor.lit = true; if (beat.running) beat.restart(); }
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
                id: dot
                required property int index
                property bool born: false
                function grow() { born = true; }
                Component.onCompleted: Qt.callLater(dot.grow)   // a spring does not move when created
                x: index * input.pitch + (input.pitch - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.passwordDot
                height: width
                radius: width / 2
                color: Theme.text
                scale: Math.max(0, size.value)
                visible: scale > 0.01
                Spring { id: size; moves: true; target: dot.born && input.hidden && dot.index < input.length ? 1 : 0 }
            }
        }
    }
}
