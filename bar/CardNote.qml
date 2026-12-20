import QtQuick
import qs.common

// A short line of explanation or of error, in a card.
Label {
    visible: text !== ""
    x: 10
    width: (parent?.width ?? 0) - 20
    topPadding: Theme.settingsTileGap
    bottomPadding: 6
    color: Theme.dimmed
    wrapMode: Text.WordWrap
}
