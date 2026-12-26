import QtQuick
import qs.common
import qs.common.options
import qs.pieces

// The plate of a widget, or of some joined, with room around it for the shadow.
Item {
    id: glass
    required property var screen
    required property rect place     // on its screen
    property var lines: []           // between those joined
    property real lined: 1
    property point shift             // of the lines, while the plate changes size
    readonly property int pad: Theme.smallShadowReach + Theme.smallShadowDrop

    width: place.width + 2 * pad
    height: place.height + 2 * pad

    MenuGlass {
        side: "top"   // not of the bar
        anchors.fill: parent
        screen: glass.screen
        wallpaper: WallpaperFile.pathFor(glass.screen.name)
        windows: false
        low: true
        detached: true
        offset: glass.pad
        across: glass.place.x - glass.pad
        down: glass.place.y - glass.pad
        l: glass.pad
        r: glass.pad + glass.place.width
        b: glass.place.height
        c: Theme.menuRadius
    }
    Repeater {
        model: glass.lines
        Rectangle {
            required property rect modelData
            x: glass.pad + modelData.x + glass.shift.x
            y: glass.pad + modelData.y + glass.shift.y
            width: modelData.width
            height: modelData.height
            color: Theme.outline
            opacity: glass.lined
        }
    }
}
