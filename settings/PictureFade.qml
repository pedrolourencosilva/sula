import QtQuick
import QtQuick.Effects
import qs.common

// What is inside ends in the glass under it, as `strength` goes from 0 to 1, and has round corners
// while it is a block. Drawn again only when something in it changes.
Item {
    id: fade
    property real strength: 1
    property real radius: 0
    property real rasterDensity: 0

    layer.enabled: true
    readonly property size raster: rasterDensity > 0
        ? Qt.size(Math.ceil(width * rasterDensity), Math.ceil(height * rasterDensity)) : Qt.size(0, 0)
    layer.textureSize: raster
    layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; maskSpreadAtMin: 1; maskThresholdMin: 0.5 }

    Item {
        id: mask
        parent: fade.parent   // outside what it cuts
        width: fade.width
        height: fade.height
        visible: false
        layer.enabled: true
        layer.textureSize: fade.raster
        Rectangle {
            anchors.fill: parent
            radius: fade.radius
            gradient: Gradient {
                GradientStop { position: 0.55; color: "white" }
                GradientStop { position: 0.96; color: Qt.alpha("white", 1 - fade.strength) }
            }
        }
    }
}
