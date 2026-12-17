import QtQuick
import qs.common

// Behind what was searched for, lit for a moment. A child of it, with a negative z.
Rectangle {
    id: found
    required property var view   // the settings
    required property string name
    readonly property bool on: view.found === name

    z: -1
    anchors { fill: parent; margins: -8 }
    radius: Theme.menuRadius
    color: Theme.settingsTileColor
    opacity: Math.max(0, Math.min(1, light.value))
    Spring { id: light; target: found.on ? 1 : 0 }
    onOnChanged: if (on) view.reveal(parent)
    Component.onCompleted: if (on) view.reveal(parent)
}
