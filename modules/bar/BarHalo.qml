import QtQuick
import qs.common
import qs.common.options

// The dark shadow behind what the floating bar shows (halo.frag), where the wallpaper needs it. Drawn again only when the bar
// changes, and there is none at all over a wallpaper that needs none.
Item {
    id: halo
    required property Item of
    property real strength: 1
    property matrix4x4 needs: BarTone.shade
    property bool needed: Place.plate < 1 && BarTone.shaded

    Loader {
        anchors.fill: parent
        active: halo.needed && halo.strength > 0
        sourceComponent: ShaderEffect {
            readonly property vector2d pixel: Qt.vector2d(1 / Math.max(1, width), 1 / Math.max(1, height))
            readonly property real upright: Place.upright ? 1 : 0
            readonly property color color: Theme.dark
            readonly property matrix4x4 needs: halo.needs
            // Soft anyway: both at one pixel per unit, whatever the scale of the screen, and enlarged smoothly
            readonly property size small: Qt.size(Math.max(1, Math.round(width)), Math.max(1, Math.round(height)))
            readonly property ShaderEffectSource source: taken
            // A child, not only a property: outside the window's items, sula crashed when the screen went away
            ShaderEffectSource { id: taken; visible: false; sourceItem: halo.of; smooth: true; textureSize: small }
            layer { enabled: true; smooth: true; textureSize: small }
            opacity: halo.strength * (1 - Place.plate)   // comes as the glass of the bar goes
            fragmentShader: Qt.resolvedUrl("../../common/halo.frag.qsb")
        }
    }
}
