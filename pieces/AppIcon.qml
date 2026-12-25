import QtQuick
import Quickshell
import Quickshell.Widgets

// The icon of an app, read with as many pixels as it is drawn with. `IconImage` alone reads it at its size in the layout,
// which comes out soft on a display with any scale.
IconImage {
    id: icon
    property real zoom: 1   // how much larger than its size it is drawn
    readonly property int pixels: Math.ceil(actualSize * zoom * (QsWindow.window?.devicePixelRatio ?? 1))
    backer.sourceSize { width: icon.pixels; height: icon.pixels }
}
