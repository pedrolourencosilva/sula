import QtQuick
import qs.common

// Lines of a section that are there only while another line allows them: they grow in and out with the spring,
// as what unfolds under a line, and take no room while they are out. Only in a column with no spacing, which would go at
// once at the end: the gap goes inside, as an Item.
Item {
    id: appear
    property bool shown: false
    property bool ready: true   // while it is not known if the lines can be there; what is then found is just there
    property real bleed: 0      // how far past its sides what it holds may be drawn: the symbol of a section
    default property alias lines: inside.data

    width: parent?.width ?? 0
    height: inside.height * Math.max(0, spread.value)
    visible: height > 0.5
    onReadyChanged: if (ready) Qt.callLater(() => { spread.snap(); fade.snap(); })
    MenuSpring { id: fade; target: appear.shown ? 1 : 0 }   // with Reduce motion they only fade in
    MenuSpring { id: spread; moves: true; target: appear.shown ? 1 : 0 }
    Item {
        x: -appear.bleed
        width: parent.width + 2 * appear.bleed
        height: parent.height
        clip: spread.value < 1   // still, the hover boxes reach past the lines
        Column {
            id: inside
            x: appear.bleed
            width: appear.width
            opacity: fade.veil()
        }
    }
}
