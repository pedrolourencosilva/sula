import QtQuick
import qs.common

// The glass of the dock and the window switcher (common/liquid.frag): its round edge bends what is behind, when there is a
// picture of it. Without one (it did not come, or the glass is solid) it is the same glass, with no bending.
// With the liquid glass off (Options.liquid) it is a flat plate, with the thin line and no light in the edge.
Item {
    id: plate
    property real radius: Math.min(Theme.dockRadius, height / 2)
    property real full: Theme.dockHeight   // the height at which the shadow is whole
    readonly property real unit: Math.min(1, height / full)

    property var behind: null              // the picture, a texture
    property size room: Qt.size(1, 1)      // its size
    property rect place                    // where the plate is in it
    property real ready: behind ? 1 : 0    // whether it came. Without it, the edge does not bend, and the rest is the same
    property bool hollow: false            // the middle is see-through: what is behind it is really there, live
    property bool liquid: Options.liquid
    property color tint: BarTone.liquid    // the colour of the glass, and how solid it is
    property real shadow: Theme.liquidShadow
    property real names: 0                 // the height at the bottom with text on it: darker, when it is light behind
    property real bend: 1                  // it takes form by bending the light, more than by fading in
    property real size: Math.max(1, Math.min(Theme.liquidGrowth, height / Theme.dockHeight))   // a larger piece is thicker
    visible: opacity > 0 && height > 0

    Loader {
        id: liquid
        readonly property real pad: Math.ceil(Theme.liquidSpread * plate.unit * plate.size)
        anchors.fill: parent
        anchors.margins: -pad
        active: plate.opacity > 0
        sourceComponent: ShaderEffect {
            readonly property var source: plate.behind
            readonly property real pad: liquid.pad
            readonly property size size: Qt.size(plate.width, plate.height)
            readonly property real radius: Math.min(plate.radius, plate.height / 2)
            readonly property real bezel: Math.max(1, Math.min(Theme.liquidBezel * plate.size, plate.height * 0.42))
            readonly property real thick: bezel * Theme.liquidDepth
            readonly property real frost: Theme.liquidFrost * plate.unit * Math.pow(plate.size, 3)   // and scatters more
            readonly property real fringe: Theme.liquidFringe
            readonly property real rim: plate.liquid ? Theme.liquidRim : Theme.liquidBarRim
            readonly property real lift: plate.liquid ? Theme.liquidLift : 0
            readonly property real dim: Theme.liquidDim * (plate.hollow ? 0.67 : 1)
            readonly property real shadow: plate.shadow
            readonly property real seen: Math.max(0, Math.min(1, plate.ready))
            readonly property real glow: plate.liquid ? Theme.liquidGlow : 0
            readonly property real mirror: plate.liquid ? Theme.liquidMirror : 0
            readonly property real around: Theme.liquidAround * plate.unit
            readonly property real names: plate.names
            readonly property real cap: Theme.liquidCap
            readonly property real hollow: plate.hollow ? 1 : 0
            readonly property real bend: Math.max(0, Math.min(1, plate.bend))
            readonly property real density: Screen.devicePixelRatio
            readonly property size room: plate.room
            readonly property rect place: plate.place
            readonly property color tint: plate.tint
            readonly property color veil: BarTone.veil
            vertexShader: Qt.resolvedUrl("../common/liquid.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../common/liquid.frag.qsb")
        }
    }
}
