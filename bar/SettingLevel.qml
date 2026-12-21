import QtQuick
import qs.common

// A level: the slider of the bar menus, with a percentage or named ends.
SettingLine {
    id: level
    property real level_: 0
    property string low: ""
    property string high: ""
    readonly property bool namedEnds: low !== "" && high !== ""
    signal moved(real value)
    signal settled(real value)
    clickable: false

    FontMetrics { id: percentageMetrics; font: percentage.font }
    Column {
        width: Math.max(80, level.width - Math.min(240, level.width * 0.45) - level.inset
            - (level.namedEnds ? 0 : percentage.width + parent.spacing))
        anchors.verticalCenter: parent.verticalCenter
        Slider {
            width: parent.width
            value: level.level_
            onMoved: at => level.moved(at)
            onSettled: at => level.settled(at)
        }
        Item {
            visible: level.namedEnds
            width: parent.width
            height: Math.max(lowLabel.implicitHeight, highLabel.implicitHeight)
            Label { id: lowLabel; anchors.left: parent.left; text: level.low; color: Theme.dimmed }
            Label { id: highLabel; anchors.right: parent.right; text: level.high; color: Theme.dimmed }
        }
    }
    Label {
        id: percentage
        visible: !level.namedEnds
        opacity: level.usable ? 1 : 0   // no number where there is no level
        width: Math.ceil(Math.max(implicitWidth, percentageMetrics.advanceWidth("100 %")))
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        text: Math.round(level.level_ * 100) + " %"
        color: Theme.dimmed
    }
}
