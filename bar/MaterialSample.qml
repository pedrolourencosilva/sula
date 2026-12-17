import QtQuick
import Quickshell.Widgets
import qs.common

// A panel of a material over a piece of the wallpaper; liquid with the real glass.
Item {
    id: sample
    property color solid: "transparent"
    property bool glass: false

    ClippingRectangle {
        anchors { fill: parent; margins: 6 }
        radius: Theme.menuRadius - 6
        color: Theme.dark
        WallpaperPicture { anchors.centerIn: parent; width: parent.width * 3; height: parent.height * 3; sourceSize.width: 900 }
        Item {
            anchors { fill: parent; leftMargin: 26; rightMargin: 26; topMargin: 16; bottomMargin: 16 }
            Rectangle { visible: !sample.glass; anchors.fill: parent; radius: 12; color: sample.solid }
            Loader {
                anchors.fill: parent
                active: sample.glass
                sourceComponent: AppGlass { radius: 12; liquid: true; tint: Qt.alpha(BarTone.liquid, 0) }
            }
            Column {
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7
                Rectangle { width: 44; height: 5; radius: 3; color: Theme.text }
                Rectangle { width: 66; height: 5; radius: 3; color: Qt.alpha(Theme.text, 0.55) }
                Rectangle { width: 32; height: 5; radius: 3; color: Qt.alpha(Theme.text, 0.55) }
            }
        }
    }
}
