import QtQuick
import qs.common

// The box behind what is selected or pointed at in a list or a menu: a light fill inside a thin line, as the edge of the glass.
// Buttons, fields and tiles keep Theme.highlight.
Rectangle {
    property bool tinted: false   // in the settings, which borrow the wallpaper's hue with its Material
    readonly property bool hued: tinted && Theme.settingsTinted()
    radius: Theme.tileRadius
    color: hued ? Qt.alpha(Theme.settingsAccent(), 0.09) : Theme.selection
    border { width: 1; color: hued ? Qt.alpha(Theme.settingsAccent(), 0.22) : Theme.selectionLine }
}
