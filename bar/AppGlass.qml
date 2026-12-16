import QtQuick
import QtQuick.Effects
import qs.common

Item {
    id: plate
    property bool reflective: false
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
        color: plate.reflective ? BarTone.dockGlass : BarTone.appGlass
    }
    Rectangle {
        anchors.fill: parent
        visible: plate.reflective
        radius: plate.radius
        border { width: 1; color: Theme.dockRim }
        gradient: Theme.dockReflection
    }
}
