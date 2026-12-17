import QtQuick
import qs.common

// A choice written on its line, as segmented buttons after the name.
SettingLine {
    id: pick
    property var options: []      // the names
    property string value: ""     // none lit when it is not one of them
    signal picked(string value)
    clickable: false
    tall: Theme.settingsAction

    PictureChoice {
        width: pick.width - Math.min(240, pick.width * 0.4) - Theme.settingsInset
        height: implicitHeight
        pictureHeight: Theme.settingsAction
        options: pick.options.map(name => ({ value: name, name: name }))
        value: pick.value
        onChosen: value => pick.picked(value)
    }
}
