import QtQuick
import QtQuick.Effects
import qs.common

// The glass of the dock and the window switcher. With a picture of what is behind it, it is liquid: the round
// edge bends that picture and the rest softens it (common/liquid.frag). Without one, or until it comes, plain.
Item {
    id: plate
    property real radius: Math.min(Theme.dockRadius, height / 2)
    property real full: Theme.dockHeight   // the height at which the shadow is whole
    readonly property real unit: Math.min(1, height / full)

    property var behind: null              // the picture, a texture
    property size room                     // its size
    property rect place                    // where the plate is in it
    property real ready: behind ? 1 : 0    // goes from plain to liquid
    visible: opacity > 0 && height > 0

    RectangularShadow {
        anchors.fill: parent
        radius: plate.radius
        blur: Theme.appShadowBlur * plate.unit
        offset: Qt.vector2d(0, Theme.appShadowDrop * plate.unit)
        color: Theme.appShadow
    }
    Item {   // plain
        anchors.fill: parent
        visible: plate.ready < 1 || !plate.behind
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
    Loader {
        anchors.fill: parent
        active: plate.behind !== null && plate.ready > 0
        sourceComponent: ShaderEffect {
            opacity: Math.min(1, plate.ready)
            readonly property var source: plate.behind
            readonly property real radius: Math.min(plate.radius, height / 2)
            readonly property real bezel: Math.max(1, Math.min(Theme.liquidBezel, height * 0.42))
            readonly property real thick: bezel * Theme.liquidDepth
            readonly property real frost: Theme.liquidFrost * plate.unit
            readonly property real fringe: Theme.liquidFringe
            readonly property real rim: Theme.liquidRim
            readonly property real density: Screen.devicePixelRatio
            readonly property size size: Qt.size(width, height)
            readonly property size room: plate.room
            readonly property rect place: plate.place
            readonly property color tint: BarTone.liquid
            fragmentShader: Qt.resolvedUrl("../common/liquid.frag.qsb")
        }
    }
}
