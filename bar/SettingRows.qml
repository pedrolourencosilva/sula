import QtQuick
import qs.common

// The lines of a section, stacked. What is above and below is measured from what the lines show, not
// from their hover boxes.
Item {
    id: group
    default property alias lines: rows.data
    width: parent?.width ?? 0
    // What is out under the last line has no hover box to spare below it: it takes its room.
    readonly property var last: Array.from(rows.children).filter(c => c.visible && c.height > 0).pop()
    height: Math.max(0, rows.height - 2 * Theme.settingsLinePad + Math.min(Theme.settingsLinePad, last?.outBelow ?? 0))
    Column {
        id: rows
        y: -Theme.settingsLinePad
        width: parent.width
    }
}
