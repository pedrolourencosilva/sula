import QtQuick
import qs.common
import qs.pieces

// A level: the slider of the bar menus, with a percentage or named ends.
SettingLine {
    id: level
    property real level_: 0
    property string low: ""
    property string high: ""
    property bool showCurrentBelow: false
    readonly property bool namedEnds: low !== "" && high !== ""
    signal moved(real value)
    signal settled(real value)
    clickable: false

    FontMetrics { id: percentageMetrics; font: percentage.font }
    Slider {
        id: slider
        width: Math.max(80, level.width - Math.min(240, level.width * 0.45) - level.inset
            - (level.namedEnds ? 0 : percentage.width + parent.spacing))
        anchors.verticalCenter: parent.verticalCenter
        value: level.level_
        wheels: false   // the wheel scrolls the page: over a slider it changed it in passing
        onMoved: at => level.moved(at)
        onSettled: at => level.settled(at)
    }
    below: Item {
        x: level.width - level.inset - width
        y: -Theme.settingsLinePad
        width: slider.width
        height: level.namedEnds ? Math.max(lowLabel.implicitHeight, highLabel.implicitHeight) : 0
        visible: level.namedEnds

        Label { id: lowLabel; anchors.left: parent.left; text: level.low; color: Theme.dimmed }
        Label { id: highLabel; anchors.right: parent.right; text: level.high; color: Theme.dimmed }
        Counted {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: opacity > 0
                && x >= lowLabel.x + lowLabel.width + Theme.settingsLinePad
                && x + width <= highLabel.x - Theme.settingsLinePad
            opacity: Math.max(0, Math.min(1, readoutFade.value))
            text: percentage.text
            count: percentage.count
            held: slider.held
            Spring { id: readoutFade; target: level.showCurrentBelow && level.usable && slider.interacting ? 1 : 0 }
            color: Theme.dimmed
        }
    }
    Counted {
        id: percentage
        visible: !level.namedEnds
        opacity: level.usable ? 1 : 0   // no number where there is no level
        width: Math.ceil(Math.max(implicitWidth, percentageMetrics.advanceWidth("100%")))
        anchors.verticalCenter: parent.verticalCenter
        toRight: true
        count: Math.round(level.level_ * 100)
        held: slider.held
        text: count + "%"
        color: Theme.dimmed
    }
}
