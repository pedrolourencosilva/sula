import QtQuick
import qs.common

// A screen turned, with its bar.
Item {
    id: turned
    property int angle: 0
    Rectangle {
        anchors.centerIn: parent
        width: 46; height: 28; radius: 5
        rotation: turned.angle
        color: Theme.highlight
        Rectangle { width: parent.width; height: 5; topLeftRadius: 5; topRightRadius: 5; color: Theme.text }
    }
}
