import QtQuick
import qs.common

// The glass of the dock and the window switcher (common/liquid.frag): clear, with what is behind it sharp and live.
// Its round edge bends what is behind, when there is a picture of it (Backdrop); without one it does not bend.
// With the liquid glass off (Options.liquid) it is a flat plate, with the thin line and no light in the edge.
Item {
    id: plate
    property real radius: Math.min(Theme.dockRadius, height / 2)
    property real full: Theme.dockHeight   // the height at which the shadow is whole
    readonly property real unit: Math.min(1, height / full)

    property var behind: null              // the picture, a texture
    property size room: Qt.size(1, 1)      // its size
    property rect place                    // where the plate is in it
    property real ready: behind ? 1 : 0    // whether it came
    property bool liquid: Options.liquid
    property color tint: BarTone.liquid    // the colour of the glass, and how solid it is
    property real shadow: Theme.liquidShadow
    property real names: 0                 // the height at the bottom with text on it, which is darker
    property real bend: 1                  // it takes form with its edge, more than by fading in
    visible: opacity > 0 && height > 0

    Loader {
        id: liquid
        readonly property real pad: Math.ceil(Theme.liquidSpread * plate.unit)
        anchors.fill: parent
        anchors.margins: -pad
        active: plate.opacity > 0
        sourceComponent: ShaderEffect {
            readonly property var source: plate.behind
            readonly property size room: plate.room
            readonly property rect place: plate.place
            readonly property real seen: plate.behind && plate.liquid ? Math.max(0, Math.min(1, plate.ready)) : 0
            readonly property real thick: bezel * Theme.liquidDepth
            readonly property real fringe: Theme.liquidFringe
            readonly property real pad: liquid.pad
            readonly property size size: Qt.size(plate.width, plate.height)
            readonly property real radius: Math.min(plate.radius, plate.height / 2)
            readonly property real bezel: Math.max(1, Math.min(Theme.liquidBezel, plate.height * 0.42))
            readonly property real rim: plate.liquid ? Theme.liquidRim : Theme.liquidBarRim
            readonly property real dim: Theme.liquidDim
            readonly property real shadow: plate.shadow
            readonly property real glow: plate.liquid ? Theme.liquidGlow : 0
            readonly property real white: plate.liquid ? Theme.liquidWhite : 0
            readonly property real names: plate.names
            readonly property real ground: Theme.liquidNames
            readonly property real bend: Math.max(0, Math.min(1, plate.bend))
            readonly property real density: Screen.devicePixelRatio
            readonly property color tint: plate.tint
            fragmentShader: Qt.resolvedUrl("../common/liquid.frag.qsb")
        }
    }
}
