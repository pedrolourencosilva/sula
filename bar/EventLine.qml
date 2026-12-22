import QtQuick
import QtQuick.Layouts
import qs.common

// An event in a line: when, then what.
RowLayout {
    property string when: ""
    property string title: ""
    property bool past: false
    spacing: 10
    Label {
        visible: text !== ""
        text: parent.when
        color: parent.past ? Theme.disabled : Theme.dimmed
    }
    Label {
        text: parent.title
        color: parent.past ? Theme.disabled : Theme.text
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
}
