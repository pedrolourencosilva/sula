import QtQuick
import QtQuick.Effects
import qs.common

// The glass of the dock and the window switcher. Liquid (common/liquid.frag) when given a texture
// for what is behind: the round edge bends it. Plain otherwise.
Item {
    id: plate
    property real radius: Math.min(Theme.dockRadius, height / 2)
    property real full: Theme.dockHeight   // the height at which the shadow is whole
    readonly property real unit: Math.min(1, height / full)

    property var behind: null              // the picture, a texture
    property size room                     // its size
    property rect place                    // where the plate is in it
    property real ready: behind ? 1 : 0    // whether it came. Without it, the edge does not bend, and the rest is the same
    property bool hollow: false            // the middle is see-through: what is behind it is really there, live
    property real bend: 1                  // it takes form by bending the light, more than by fading in
    readonly property real size: Math.max(1, Math.min(Theme.liquidGrowth, height / Theme.dockHeight))   // a larger piece is thicker
    visible: opacity > 0 && height > 0

    RectangularShadow {
        anchors.fill: parent
        radius: plate.radius
        blur: Theme.appShadowBlur * plate.unit
        offset: Qt.vector2d(0, Theme.appShadowDrop * plate.unit)
        color: Theme.appShadow
        visible: !plate.behind   // the liquid glass has its own
    }
    Item {   // plain
        anchors.fill: parent
        visible: !plate.behind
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
        id: liquid
        readonly property real pad: Math.ceil(Theme.liquidSpread * plate.unit * plate.size)
        anchors.fill: parent
        anchors.margins: -pad
        active: plate.behind !== null
        sourceComponent: ShaderEffect {
            readonly property var source: plate.behind
            readonly property real pad: liquid.pad
            readonly property size size: Qt.size(plate.width, plate.height)
            readonly property real radius: Math.min(plate.radius, plate.height / 2)
            readonly property real bezel: Math.max(1, Math.min(Theme.liquidBezel * plate.size, plate.height * 0.42))
            readonly property real thick: bezel * Theme.liquidDepth
            readonly property real frost: Theme.liquidFrost * plate.unit * Math.pow(plate.size, 3)   // and scatters more
            readonly property real fringe: Theme.liquidFringe
            readonly property real rim: Theme.liquidRim
            readonly property real lift: Theme.liquidLift
            readonly property real dim: Theme.liquidDim * (plate.hollow ? 0.5 : 1)   // whole only under names, which are white
            readonly property real shadow: Theme.liquidShadow
            readonly property real seen: Math.max(0, Math.min(1, plate.ready))
            readonly property real glow: Theme.liquidGlow
            readonly property real mirror: Theme.liquidMirror
            readonly property real around: Theme.liquidAround * plate.unit
            readonly property real hollow: plate.hollow ? 1 : 0
            readonly property real bend: Math.max(0, Math.min(1, plate.bend))
            readonly property real density: Screen.devicePixelRatio
            readonly property size room: plate.room
            readonly property rect place: plate.place
            readonly property color tint: BarTone.liquid
            readonly property color veil: BarTone.veil
            vertexShader: Qt.resolvedUrl("../common/liquid.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../common/liquid.frag.qsb")
        }
    }
}
