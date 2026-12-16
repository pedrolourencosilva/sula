import QtQuick
import qs.common

// The box of everything small that pops up: the right click menus and the names in the dock.
Rectangle {
    id: box
    property color tint: BarTone.popup
    radius: 12
    color: Options.liquid ? "transparent" : tint
    border { width: Options.liquid ? 0 : 1; color: Theme.outline }
    Loader {
        anchors.fill: parent
        active: Options.liquid
        sourceComponent: AppGlass { radius: box.radius; tint: box.tint; shadow: 0; hollow: true }   // its window ends with it
    }
}
