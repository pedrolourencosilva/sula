import QtQuick
import qs.common

// A short line of explanation or of error below a setting, as far from the words around it as two lines are.
Label {
    visible: text !== ""
    x: Theme.settingsInset
    width: (parent?.width ?? 0) - 2 * x
    topPadding: Theme.settingsLinePad
    bottomPadding: Theme.settingsLinePad
    color: Theme.dimmed
    wrapMode: Text.WordWrap
}
