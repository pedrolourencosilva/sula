import QtQuick
import Quickshell.Widgets
import qs.common

// A small picture of the desktop, with the glass, the dock and the window switcher as chosen: it
// changes with them.
Item {
    id: mini
    property real lift: 0    // of the dock, for what is written under it
    property real inset: 0   // of the menu, for what is at its right
    property real start: 3 * unit   // of the bar's marks: further in where the corner is round
    property real barHeight: 5 * unit
    readonly property real unit: Math.min(width / 100, height / 56)

    component Line: Rectangle { color: Theme.text; height: 1.7 * mini.unit; radius: height / 2 }

    WallpaperPicture { anchors.fill: parent }
    Rectangle {   // the bar
        width: parent.width
        height: mini.barHeight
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
        y: mini.barHeight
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
    Rectangle {   // the window switcher, open: the chosen one grows or, on glass, has a light under it
        id: switcher
        readonly property real cell: 10 * mini.unit
        readonly property real clear: Math.max(0, Math.min(1, 1 - plate.value))
        anchors.horizontalCenter: parent.horizontalCenter
        y: (mini.barHeight + dock.y - height) / 2
        width: 3 * cell + 4 * mini.unit
        height: cell + 6 * mini.unit
        radius: 3 * mini.unit
        color: Qt.alpha(BarTone.panel, BarTone.panel.a * (1 - clear))
        border { width: 1; color: Qt.alpha(Theme.outline, Theme.outline.a * (1 - clear)) }
        Spring { id: plate; target: Options.switcher === "none" ? 0 : 1 }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1.5 * mini.unit
            width: switcher.cell
            height: width
            radius: 2 * mini.unit
            color: Theme.highlight
            opacity: 1 - switcher.clear
        }
        Repeater {
            model: Dock.keys.slice(0, 3)
            IconImage {
                required property string modelData
                required property int index
                x: 2 * mini.unit + index * switcher.cell + (switcher.cell - width) / 2
                y: 1.5 * mini.unit + (switcher.cell - height) / 2
                width: 7 * mini.unit
                height: width
                scale: index === 1 ? 1 + (Theme.dockZoom - 1) * switcher.clear : 1
                source: Dock.icon(modelData)
            }
        }
        Line {   // its name
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 1.6 * mini.unit }
            width: 12 * mini.unit
        }
    }
    Rectangle {   // the dock, with its own first apps
        id: dock
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: mini.lift }
        width: apps.width + 4 * mini.unit
        height: 10 * mini.unit
        radius: 3 * mini.unit
        color: Qt.alpha(Dock.glass, Dock.glass.a * Math.max(0, glass.value))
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
