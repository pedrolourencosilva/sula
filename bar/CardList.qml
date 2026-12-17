import QtQuick
import qs.common

// The items of a list that is added to and taken from, scrolling when long, so that what adds
// stays in sight.
Flickable {
    acceptedButtons: Qt.NoButton   // a press is a click, also just after the wheel
    default property alias content: lines.data
    width: parent?.width ?? 0
    height: Math.min(lines.height, Theme.menuListHeight)
    contentHeight: lines.height
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    Column {
        id: lines
        width: parent.width
    }
}
