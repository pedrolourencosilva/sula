import QtQuick
import qs.common
import qs.services
import qs.common.state

// Where the launcher is written in: in the bar, or in the launcher's own glass where there is none.
// The text starts where "Search" does. Once longer, it grows to both sides, to stay in the middle.
Item {
    id: field
    property real swapped: 0   // from the launcher (0) to the clipboard history (1)
    property real picked: 0    // to the emoji
    property real listed: 0    // to the shortcuts
    property color ink: Theme.text
    readonly property color dimmedInk: Qt.alpha(ink, BarTone.barDimmed)
    property real turned: 0    // and from either to the wallpaper picker
    readonly property var source: Launch.source
    readonly property var prompt: ({ apps: hint, clipboard: clipboardHint, emoji: emojiHint, shortcuts: shortcutsHint, wallpapers: wallpaperHint })[Launch.mode]
    clip: true

    Component.onCompleted: input.forceActiveFocus()
    Window.onActiveChanged: if (!Window.active) Launch.keyboardLost()

    readonly property int edge: 16
    readonly property real total: input.contentWidth + (rest.text === "" ? 0 : rest.implicitWidth + 2)
    Spring {
        id: place; moves: true
        target: Math.max(field.edge, (field.width - Math.max(field.prompt.implicitWidth, field.total)) / 2 - Theme.launcherNudge)
        onTargetChanged: snap()   // the letters stay where they are written
    }

    TextInput {
        id: input
        x: place.value
        width: Math.min(field.width - 2 * field.edge, contentWidth + 2)
        anchors.verticalCenter: parent.verticalCenter
        clip: contentWidth > width
        color: field.ink
        selectionColor: Theme.highlight
        selectedTextColor: field.ink
        renderType: TextInput.CurveRendering
        font.family: Theme.fontFamily   // as the clock
        font.pixelSize: Theme.fontSize
        font.weight: Theme.strongWeight
        font.variableAxes: TextLine.usual

        cursorDelegate: TextCursor {
            field: input
            visible: input.text !== ""   // alone beside "Search", it made the word look off centre
            beating: Launch.open && input.text !== ""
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
            const name = ({ [Qt.Key_Escape]: "escape", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down", [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Return]: "enter", [Qt.Key_Enter]: "enter" })[e.key];
            if (Launch.menu?.open && name) Launch.menu.take(name);
            else if (e.key === Qt.Key_Menu || e.key === Qt.Key_F10 && (e.modifiers & Qt.ShiftModifier)) field.source.offer?.();
            else if (e.key === Qt.Key_Escape) Launch.close();
            else if (field.source === Wallpapers && (e.key === Qt.Key_Left || e.key === Qt.Key_Right)) Wallpapers.move(e.key === Qt.Key_Right ? 1 : -1);
            else if (field.source === Emoji && (e.key === Qt.Key_Left || e.key === Qt.Key_Right)) Emoji.across(e.key === Qt.Key_Right ? 1 : -1);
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
        color: field.dimmedInk
        font.weight: Theme.strongWeight
        font.variableAxes: TextLine.usual
    }
    component FieldHint: Label {   // that this is written in: the magnifier and what it searches. What is written starts where the word does
        property real shown: 1
        visible: input.text === ""
        anchors { centerIn: parent; horizontalCenterOffset: -Theme.launcherNudge }
        opacity: Math.max(0, Math.min(1, shown))
        color: field.dimmedInk
        font.weight: Theme.strongWeight
        font.variableAxes: TextLine.usual
        Icon {
            anchors { right: parent.left; rightMargin: 7; verticalCenter: parent.verticalCenter }
            path: Icons.search
            size: Theme.smallIconSize
            color: field.dimmedInk
        }
    }
    FieldHint { id: hint; text: "Search"; shown: 1 - 2 * Math.max(field.swapped, field.picked, field.listed, field.turned) }
    FieldHint { id: clipboardHint; text: "Search clipboard"; shown: 2 * (field.swapped - field.picked - field.listed - field.turned) - 1 }
    FieldHint { id: emojiHint; text: "Search emoji"; shown: 2 * (field.picked - field.listed - field.turned) - 1 }
    FieldHint { id: shortcutsHint; text: "Search shortcuts"; shown: 2 * (field.listed - field.turned) - 1 }
    FieldHint { id: wallpaperHint; text: "Search wallpapers"; shown: 2 * field.turned - 1 }
}
