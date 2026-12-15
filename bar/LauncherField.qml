import QtQuick
import qs.common

// Where the launcher is written in: in the bar, or in the launcher's own glass where there is none.
// The text starts where "Search" does. Once longer, it grows to both sides, to stay in the middle.
Item {
    id: field
    property real swapped: 0   // from the launcher (0) to the clipboard history (1)
    property real turned: 0    // and from either to the wallpaper picker
    readonly property var source: Launch.source
    readonly property var prompt: ({ apps: hint, clipboard: clipboardHint, wallpapers: wallpaperHint })[Launch.mode]
    clip: true

    Component.onCompleted: input.forceActiveFocus()
    Window.onActiveChanged: if (!Window.active) Launch.keyboardLost()

    readonly property int edge: 16
    readonly property real total: input.contentWidth + (rest.text === "" ? 0 : rest.implicitWidth + 2)
    Spring {
        id: place
        target: Math.max(field.edge, (field.width - Math.max(field.prompt.implicitWidth, field.total)) / 2 - Theme.launcherNudge)
        onTargetChanged: if (input.text === "") snap()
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

        onTextEdited: {
            Cove.typed(text.length < field.source.query.length);
            field.source.type(text);
        }
        Component.onCompleted: text = field.source.query
        Connections {
            target: field
            function onSourceChanged() { input.text = field.source.query; }
        }
        Connections {
            target: field.source
            function onQueryChanged() { if (input.text !== field.source.query) input.text = field.source.query; }
        }

        Keys.onPressed: e => {
            const end = cursorPosition === text.length && selectedText === "";
            e.accepted = true;
            if (e.key === Qt.Key_Escape) Launch.close();
            else if (field.source === Wallpapers && (e.key === Qt.Key_Left || e.key === Qt.Key_Right)) Wallpapers.move(e.key === Qt.Key_Right ? 1 : -1);
            else if (e.key === Qt.Key_Down) field.source.move(1);
            else if (e.key === Qt.Key_Up) field.source.move(-1);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) field.source.choose((e.modifiers & Qt.ShiftModifier) !== 0);
            else if (e.key === Qt.Key_Delete && (e.modifiers & Qt.ShiftModifier) && field.source === Clipboard && Clipboard.current) Clipboard.remove(Clipboard.current);
            else if (e.key === Qt.Key_Tab) { if (field.source.completion !== "") field.source.type(field.source.query + field.source.completion); }
            else if (e.key === Qt.Key_Right && end && field.source.unfolded !== field.source.selected && field.source.canUnfold(field.source.current)) field.source.unfold();
            else if (e.key === Qt.Key_Left && field.source.unfolded >= 0) field.source.fold();
            else e.accepted = false;
        }
    }
    Label {   // the rest of the name, faded
        id: rest
        visible: input.text !== ""
        x: input.x + input.contentWidth + 2
        anchors.verticalCenter: parent.verticalCenter
        text: field.source.completion
        color: Theme.disabled
        font.weight: Theme.strongWeight
    }
    Label {
        id: hint
        visible: input.text === ""
        anchors { centerIn: parent; horizontalCenterOffset: -Theme.launcherNudge }
        opacity: Math.max(0, Math.min(1, 1 - 2 * Math.max(field.swapped, field.turned)))
        text: "Search"
        color: Theme.dimmed
        font.weight: Theme.strongWeight
    }
    Label {
        id: clipboardHint
        visible: input.text === ""
        anchors { centerIn: parent; horizontalCenterOffset: -Theme.launcherNudge }
        opacity: Math.max(0, Math.min(1, 2 * (field.swapped - field.turned) - 1))
        text: "Clipboard"
        color: Theme.dimmed
        font.weight: Theme.strongWeight
    }
    Label {
        id: wallpaperHint
        visible: input.text === ""
        anchors { centerIn: parent; horizontalCenterOffset: -Theme.launcherNudge }
        opacity: Math.max(0, Math.min(1, 2 * field.turned - 1))
        text: "Wallpapers"
        color: Theme.dimmed
        font.weight: Theme.strongWeight
    }
}
