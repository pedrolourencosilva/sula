import QtQuick
import qs.common

// A note that may come and go while the page is open: it grows in and out with the spring, and keeps its words while it leaves.
// `gap` is above it, inside, for a column with no spacing.
Item {
    id: note
    property string text: ""
    property real gap: 0
    property alias color: words.color
    property alias topPadding: words.topPadding
    property alias bottomPadding: words.bottomPadding

    width: parent?.width ?? 0
    height: (gap + words.implicitHeight) * Math.max(0, spread.value)
    visible: height > 0.5
    clip: spread.value < 1
    MenuSpring { id: fade; target: note.text !== "" ? 1 : 0 }   // with Reduce motion it only fades in
    MenuSpring { id: spread; moves: true; target: note.text !== "" ? 1 : 0 }
    Label {
        id: words
        y: note.gap
        width: parent.width
        opacity: fade.veil()
        color: Theme.dimmed
        wrapMode: Text.WordWrap
        Component.onCompleted: text = note.text
        Connections {
            target: note
            function onTextChanged() { if (note.text !== "") words.text = note.text; }
        }
    }
}
