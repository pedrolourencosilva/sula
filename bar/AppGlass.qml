import QtQuick
import QtQuick.Effects
import qs.common

// The shadow stays under the entire plate, including its clear upper edge.
Item {
    id: plate
    property real radius: Math.min(Theme.dockRadius, height / 2)
    readonly property real unit: Math.min(1, height / Theme.dockHeight)
    visible: opacity > 0 && height > 0

    RectangularShadow {
        anchors.fill: parent
        radius: plate.radius
        blur: Theme.appShadowBlur * plate.unit
        offset: Qt.vector2d(0, Theme.appShadowDrop * plate.unit)
        color: Theme.appShadow
    }
    Rectangle {
        anchors.fill: parent
        radius: plate.radius
        gradient: Gradient {
            GradientStop { position: 0; color: BarTone.appGlass(0) }
            GradientStop { position: 0.25; color: BarTone.appGlass(0.25) }
            GradientStop { position: 0.5; color: BarTone.appGlass(0.5) }
            GradientStop { position: 0.75; color: BarTone.appGlass(0.75) }
            GradientStop { position: 1; color: BarTone.appGlass(1) }
        }
    }
}
