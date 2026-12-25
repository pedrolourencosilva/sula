import QtQuick
import qs.common

// A name on an upright bar: turned a quarter, read from top to bottom, and cut when it is too long.
Item {
    id: standing
    property string text: ""
    property color color: Theme.text
    property int fontWeight: Theme.normalWeight
    property real limit: 1000
    implicitWidth: Theme.barHeight
    implicitHeight: Math.ceil(label.width)
    Label {
        id: label
        anchors.centerIn: parent
        rotation: 90
        width: Math.min(implicitWidth, standing.limit)
        text: standing.text
        color: standing.color
        font.weight: standing.fontWeight
        elide: Text.ElideRight
    }
}
