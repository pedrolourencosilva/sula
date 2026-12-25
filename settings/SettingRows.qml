import QtQuick
import qs.common

// The lines of a section, stacked. What is above and below is measured from what the lines show, not
// from their hover boxes.
Item {
    id: group
    default property alias lines: rows.data
    width: parent?.width ?? 0
    height: Math.max(0, rows.height - 2 * Theme.settingsLinePad)
    Column {
        id: rows
        y: -Theme.settingsLinePad
        width: parent.width
    }
}
