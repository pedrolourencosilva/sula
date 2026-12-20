import QtQuick
import qs.common

// A short line of explanation or of error below a setting.
Label {
    visible: text !== ""
    x: Theme.settingsInset
    width: (parent?.width ?? 0) - 2 * x
    topPadding: Theme.settingsTileGap
    bottomPadding: 6
    color: Theme.dimmed
    wrapMode: Text.WordWrap
}
