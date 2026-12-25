import QtQuick
import qs.common
import qs.pieces
import qs.services

// On or off: always this, a line with the switch at the right. All of it is clicked.
SettingLine {
    id: toggle
    property bool on: false
    signal toggled(bool value)
    onChosen: {
        Cove.toggle(!on);
        toggled(!on);
    }
    Switch { on: toggle.on; activeColor: Theme.settingsAccent() }
}
