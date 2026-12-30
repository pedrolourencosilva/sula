import QtQuick
import qs.common

// A short status at the right of a line ("Connecting…", then "Connected"), as wide as it is. It changes at once.
Label {
    color: Theme.dimmed
    visible: text !== ""
    horizontalAlignment: Text.AlignRight
    elide: Text.ElideRight
}
