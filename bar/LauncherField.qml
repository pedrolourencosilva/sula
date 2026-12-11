import QtQuick
import qs.common

// Where the launcher is written in: in the bar, or in the launcher's own glass where there is none.
// The text lines up with the names in the list, with the rest of the name faded after it.
Item {
    id: field
    clip: true

    Component.onCompleted: input.forceActiveFocus()

    readonly property real room: width - Theme.launcherIndent - 16

    TextInput {
        id: input
        x: Theme.launcherIndent
        width: Math.min(field.room, contentWidth + 2)
        anchors.verticalCenter: parent.verticalCenter
        clip: contentWidth > field.room
        color: Theme.text
        selectionColor: Theme.highlight
        selectedTextColor: Theme.text
        renderType: TextInput.CurveRendering
        font.family: Theme.fontFamily
        font.pixelSize: Theme.launcherText
        font.weight: Theme.normalWeight
        cursorDelegate: Item {   // does not blink: nothing runs while idle
            Rectangle { x: input.text === "" ? -3 : 0; width: 1.5; height: parent.height; radius: 1; color: Theme.text }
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
    Label {
        id: rest
        x: input.x + (input.text === "" ? 0 : input.contentWidth + 2)
        anchors.verticalCenter: parent.verticalCenter
        text: input.text === "" ? "Search" : Launch.completion
        color: Theme.disabled
        font.pixelSize: Theme.launcherText
    }
}
