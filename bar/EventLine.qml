import QtQuick
import QtQuick.Layouts
import qs.common

// An event in a line: when, then what.
RowLayout {
    property string when: ""
    property string title: ""
    property bool past: false
    property real glow: 0   // the box under the pointer
    spacing: 10
    Label {
        visible: text !== ""
        text: parent.when
        color: BarTone.lit(parent.glow)
    }
    Label {
        text: parent.title
        color: parent.past ? BarTone.lit(parent.glow) : Theme.text
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
}
