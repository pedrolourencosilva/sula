import QtQuick
import qs.common

// A day of a calendar: its number, today's circle and the dot of an event.
Item {
    id: cell
    required property date day
    required property bool today
    property bool faint: false    // of another month
    property bool marked: false
    property real glow: 0         // the circle under the pointer
    width: 36
    height: 32

    Rectangle {
        anchors.centerIn: parent
        width: 28; height: 28; radius: 14
        color: cell.today ? Theme.settingsAccent() : Theme.highlight
        opacity: cell.today ? 1 : cell.glow
    }
    Label {
        anchors.centerIn: parent
        text: cell.day.getDate()
        font.weight: cell.today ? Theme.strongWeight : Theme.normalWeight
        color: cell.today ? Theme.inverse : cell.faint ? Theme.disabled : Theme.text
    }
    Rectangle {
        visible: cell.marked
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: (cell.height - 24) / 2 }
        width: 4; height: 4; radius: 2
        color: cell.today ? Theme.inverse : Theme.text
    }
}
