import QtQuick
import qs.common

// The card of what a block opened: a line per item.
Rectangle {
    id: card
    default property alias content: lines.data
    width: parent?.width ?? 0
    height: lines.height + 12
    radius: Theme.menuRadius
    color: Theme.settingsTileColor
    Column {
        id: lines
        x: 6
        y: 6
        width: parent.width - 12
    }
}
