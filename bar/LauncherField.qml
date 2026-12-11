import QtQuick
import qs.common

// Where the launcher is written in: in the bar, or in the launcher's own glass where there is none.
// What is written stays in the middle, where the clock was, with the rest of the name faded after it.
Item {
    id: field
    clip: true

    Component.onCompleted: input.forceActiveFocus()

    readonly property int edge: 16
    Spring {
        id: place
        target: Math.max(field.edge, (field.width - input.contentWidth) / 2)
        onTargetChanged: if (input.text.length < 2) snap()   // the first letter takes its place at once
    }

    TextInput {
        id: input
        x: place.value
        width: Math.min(field.width - 2 * field.edge, contentWidth + 2)
        anchors.verticalCenter: parent.verticalCenter
        clip: contentWidth > width
        color: Theme.text
        selectionColor: Theme.highlight
        selectedTextColor: Theme.text
        renderType: TextInput.CurveRendering
        font.family: Theme.fontFamily   // as the clock
        font.pixelSize: Theme.fontSize
        font.weight: Theme.strongWeight

        cursorDelegate: Item {
            id: cursor
            width: 1.5
            property bool lit: true
            function stay() { lit = true; if (beat.running) beat.restart(); }
            Rectangle {
                width: parent.width
                height: parent.height
                radius: 1
                color: Theme.text
                visible: input.text !== ""   // alone beside "Search", it made the word look off centre
                opacity: Math.max(0, Math.min(1, pulse.value))
            }
            Spring { id: pulse; target: cursor.lit ? 1 : 0 }
            Timer {   // comes and goes slowly, and stays while something is written
                id: beat
                interval: Theme.launcherPulse
                repeat: true
                running: Launch.open && input.text !== ""
                onTriggered: cursor.lit = !cursor.lit
            }
            Connections {
                target: input
                function onTextChanged() { cursor.stay(); }
                function onCursorPositionChanged() { cursor.stay(); }
            }
        }

        onTextEdited: Launch.type(text)
        Connections {
            target: Launch
            function onQueryChanged() { if (input.text !== Launch.query) input.text = Launch.query; }
        }

        Keys.onPressed: e => {
            const end = cursorPosition === text.length && selectedText === "";
            e.accepted = true;
            if (e.key === Qt.Key_Escape) Launch.close();
            else if (e.key === Qt.Key_Down) Launch.move(1);
            else if (e.key === Qt.Key_Up) Launch.move(-1);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Launch.choose();
            else if (e.key === Qt.Key_Tab) { if (Launch.completion !== "") Launch.type(Launch.query + Launch.completion); }
            else if (e.key === Qt.Key_Right && end && Launch.unfolded !== Launch.selected && Launch.canUnfold(Launch.current)) Launch.unfold();
            else if (e.key === Qt.Key_Left && Launch.unfolded >= 0) Launch.fold();
            else e.accepted = false;
        }
    }
    Label {   // the rest of the name
        visible: input.text !== ""
        x: input.x + input.contentWidth + 2
        anchors.verticalCenter: parent.verticalCenter
        text: Launch.completion
        color: Theme.disabled
        font.weight: Theme.strongWeight
    }
    Label {
        visible: input.text === ""
        anchors.centerIn: parent
        text: "Search"
        color: Theme.dimmed
        font.weight: Theme.strongWeight
    }
}
