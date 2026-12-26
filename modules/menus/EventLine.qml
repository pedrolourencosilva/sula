import QtQuick
import QtQuick.Layouts
import qs.common

// An event in a line: when, then what. With `stacks` the name goes under it if it does not fit beside.
GridLayout {
    id: line
    property string when: ""
    property string title: ""
    property bool past: false
    property real glow: 0   // the box under the pointer
    property bool stacks: false
    readonly property bool stacked: stacks && when !== "" && date.implicitWidth + columnSpacing + name.implicitWidth > width
    columns: stacked ? 1 : 2
    columnSpacing: 10
    rowSpacing: 2
    Label {
        id: date
        visible: text !== ""
        text: line.when
        color: BarTone.lit(line.glow)
    }
    Label {
        id: name
        text: line.title
        color: line.past ? BarTone.lit(line.glow) : Theme.text
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
}
