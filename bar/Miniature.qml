import QtQuick
import Quickshell.Widgets
import qs.common

// A small picture of the desktop, with the glass and the dock as chosen: it changes with them.
Item {
    id: mini
    property real lift: 0    // of the dock, for what is written under it
    property real inset: 0   // of the menu, for what is at its right
    property real start: 3 * unit   // of the bar's marks: further in where the corner is round
    readonly property real unit: Math.min(width / 100, height / 56)

    component Line: Rectangle { color: Theme.text; height: 1.7 * mini.unit; radius: height / 2 }

    WallpaperPicture { anchors.fill: parent }
    Rectangle {   // the bar
        width: parent.width
        height: 5 * mini.unit
        color: BarTone.color
        Row {
            x: mini.start
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1.5 * mini.unit
            Repeater {
                model: [7, 2, 12]
                Line { required property int modelData; width: modelData * mini.unit }
            }
        }
    }
    Rectangle {   // a menu
        x: parent.width - width - 6 * mini.unit - mini.inset
        y: 5 * mini.unit
        width: 26 * mini.unit
        height: 28 * mini.unit
        bottomLeftRadius: 3 * mini.unit
        bottomRightRadius: bottomLeftRadius
        color: BarTone.menu
        border { width: 1; color: Theme.outline }
        Column {
            x: 3 * mini.unit
            y: 4 * mini.unit
            spacing: 3 * mini.unit
            Repeater {
                model: [18, 14, 20, 11]
                Line { required property int modelData; width: modelData * mini.unit }
            }
        }
    }
    Rectangle {   // the dock, with its own first apps
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: mini.lift }
        width: apps.width + 4 * mini.unit
        height: 10 * mini.unit
        radius: 3 * mini.unit
        color: Qt.alpha(Dock.glass, Dock.glass.a * glass.value)
        Spring { id: glass; target: Options.dock === "none" ? 0 : 1 }
        Row {
            id: apps
            anchors.centerIn: parent
            spacing: 2 * mini.unit
            Repeater {
                model: Dock.keys.slice(0, 5)
                IconImage {
                    required property string modelData
                    width: 7 * mini.unit
                    height: width
                    source: Dock.icon(modelData)
                }
            }
        }
    }
}
