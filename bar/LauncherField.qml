import QtQuick
import qs.common

// Where the launcher is written in: in the bar, or in the launcher's own glass where there is none.
// The text stays in the middle, with the rest of the name faded after it.
Item {
    id: field
    clip: true

    Component.onCompleted: input.forceActiveFocus()

    readonly property real total: input.contentWidth + rest.implicitWidth
    // The faded text starts 2 px later, after the cursor. "Search" is centred without the cursor.
    readonly property real wanted: Math.max(0, (width - total) / 2 - (input.text === "" ? 2 : 1))
    Spring { id: place; target: field.wanted }

    TextInput {
        id: input
        x: Math.min(place.value, field.width - width)
        width: Math.min(field.width, contentWidth + 2)
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        color: Theme.text
        selectionColor: Theme.highlight
        selectedTextColor: Theme.text
        renderType: TextInput.CurveRendering
        font.family: Theme.fontFamily
        font.pixelSize: Theme.launcherText
        font.weight: Theme.normalWeight
        cursorDelegate: Rectangle { width: 1.5; radius: 1; color: Theme.text }   // does not blink: nothing runs while idle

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
    Label {
        id: rest
        x: input.x + input.contentWidth + 2
        anchors.verticalCenter: parent.verticalCenter
        text: input.text === "" ? "Search" : Launch.completion
        color: Theme.disabled
        font.pixelSize: Theme.launcherText
    }
}
