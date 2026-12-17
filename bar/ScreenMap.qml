import QtQuick
import Quickshell
import qs.common

// The screens as they stand, to scale. A click picks one, and the outline slides to it.
Item {
    id: map
    readonly property var screens: Quickshell.screens
    property string picked: Screen.name   // the one the settings are on
    function nameOf(s) { return s.name.startsWith("eDP") ? "Laptop" : s.model; }
    width: parent?.width ?? 0
    height: 170

    readonly property real x0: Math.min(...screens.map(s => s.x))
    readonly property real y0: Math.min(...screens.map(s => s.y))
    readonly property real across: Math.max(...screens.map(s => s.x + s.width)) - x0
    readonly property real down: Math.max(...screens.map(s => s.y + s.height)) - y0
    readonly property real k: Math.min(0.06, (width - 80) / across, (height - 24) / down)
    function placeX(s) { return (width - across * k) / 2 + (s.x - x0) * k; }
    function placeY(s) { return (height - down * k) / 2 + (s.y - y0) * k; }
    readonly property var chosen: screens.find(s => s.name === picked) ?? screens[0]

    Repeater {
        model: map.screens
        Rectangle {
            id: monitor
            required property var modelData
            x: map.placeX(modelData) + 1
            y: map.placeY(modelData) + 1
            width: modelData.width * map.k - 2
            height: modelData.height * map.k - 2
            radius: Theme.menuRadius
            color: Qt.tint(Theme.dark, Qt.alpha(Theme.text, area.containsMouse ? 0.11 : 0.07))
            Column {
                anchors.centerIn: parent
                width: parent.width - 8
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; font.weight: Theme.strongWeight; text: map.nameOf(monitor.modelData) }
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.dimmed; text: monitor.modelData.name }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { Cove.tap(); map.picked = monitor.modelData.name; }
            }
        }
    }
    Rectangle {
        visible: !!map.chosen
        x: sx.value
        y: sy.value
        width: sw.value
        height: sh.value
        radius: Theme.menuRadius
        color: "transparent"
        border { width: 2; color: Theme.text }
        Spring { id: sx; target: map.chosen ? map.placeX(map.chosen) + 1 : 0 }
        Spring { id: sy; target: map.chosen ? map.placeY(map.chosen) + 1 : 0 }
        Spring { id: sw; target: map.chosen ? map.chosen.width * map.k - 2 : 0 }
        Spring { id: sh; target: map.chosen ? map.chosen.height * map.k - 2 : 0 }
    }
}
