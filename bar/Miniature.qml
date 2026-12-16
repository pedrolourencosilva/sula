import QtQuick
import Quickshell.Widgets
import qs.common

// A small picture of the desktop, with the glass, the dock and the window switcher as chosen: it
// changes with them. What is on the desktop comes with the wallpaper, from the edges it belongs to,
// and goes back to them with `furnished`.
Item {
    id: mini
    property real lift: 0    // of the dock, for what is written under it
    property real inset: 0   // of the menu, for what is at its right
    property real start: 3 * unit   // of the bar's marks: further in where the corner is round
    property real barHeight: 5 * unit
    property real furnished: 1   // with 0, only the wallpaper
    readonly property alias arrived: photo.arrived
    readonly property real there: photo.arrived * furnished
    readonly property real unit: Math.min(width / 100, height / 56)

    // The glass of the bar and of its menu: as dense as a menu and a little lighter, or a dark tone
    // would not tell them from a dark picture at this size.
    readonly property color glass: Qt.tint(BarTone.menu, Theme.settingsTileColor)

    component Line: Rectangle { color: Theme.text; height: 1.7 * mini.unit; radius: height / 2 }

    WallpaperPicture { id: photo; anchors.fill: parent }
    Rectangle {   // the bar: with a line under it, as the real one
        id: strip
        y: -height * (1 - mini.there)
        width: parent.width
        height: mini.barHeight
        color: mini.glass
        visible: mini.there > 0
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.outline }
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
        y: mini.barHeight - 8 * mini.unit * (1 - mini.there)
        opacity: mini.there
        width: 26 * mini.unit
        height: 28 * mini.unit
        bottomLeftRadius: 3 * mini.unit
        bottomRightRadius: bottomLeftRadius
        color: mini.glass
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
        y: (mini.barHeight + parent.height - mini.lift - dock.height - height) / 2
        opacity: mini.there
        scale: 0.94 + 0.06 * mini.there   // as the real one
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
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: mini.lift - 10 * mini.unit * (1 - mini.there) }
        opacity: mini.there
        width: apps.width + 4 * mini.unit
        height: 10 * mini.unit
        radius: 3 * mini.unit
        color: Qt.alpha(Dock.glass, Dock.glass.a * Math.max(0, dockGlass.value))
        Spring { id: dockGlass; target: Options.dock === "none" ? 0 : 1 }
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
