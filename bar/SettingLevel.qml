import QtQuick
import qs.common

// A level: the slider of the bar menus, with its percentage.
SettingLine {
    id: level
    property real level_: 0
    signal moved(real value)
    signal settled(real value)
    clickable: false

    Slider {
        width: Math.max(80, level.width - Math.min(240, level.width * 0.45) - Theme.settingsInset - 46)
        anchors.verticalCenter: parent.verticalCenter
        value: level.level_
        onMoved: at => level.moved(at)
        onSettled: at => level.settled(at)
    }
    Label {
        opacity: level.usable ? 1 : 0   // no number where there is no level
        width: 36
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        text: Math.round(level.level_ * 100) + " %"
        color: Theme.dimmed
    }
}
