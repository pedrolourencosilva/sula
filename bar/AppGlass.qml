import QtQuick
import QtQuick.Effects
import qs.common

Item {
    id: plate
    property real radius: Math.min(Theme.dockRadius, height / 2)
    property real full: Theme.dockHeight   // the height at which the shadow is whole
    readonly property real unit: Math.min(1, height / full)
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
        color: BarTone.appGlass
    }
    Rectangle {
        id: outerRim
        anchors.fill: parent
        radius: plate.radius
        color: "transparent"
        border { width: 1; color: Theme.dockOuterRim }
    }
    Rectangle {   // light and shade along the rounded edge leave the centre clear
        anchors.fill: parent
        anchors.margins: outerRim.border.width
        radius: Math.max(0, plate.radius - anchors.margins)
        border { width: outerRim.border.width; color: Theme.dockRim }
        gradient: Theme.dockBevel
    }
}
