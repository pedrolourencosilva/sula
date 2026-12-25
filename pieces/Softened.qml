import QtQuick

// A picture blurred once (common/soften.frag), for the measured optics of the liquid glass (HangGlass): about
// 6.5 px of the screen, small. Drawn when the picture comes, not at every frame.
ShaderEffectSource {
    id: softened
    required property Item picture
    required property real across   // the size of the picture, in its own pixels
    required property real tall
    required property real span      // pixels of the screen it covers
    visible: false
    hideSource: true
    // Live, but it draws only when the picture changes (its texture says so): nothing while it stays as it is.
    live: true
    sourceItem: blur
    textureSize: Qt.size(blur.width, blur.height)
    ShaderEffect {
        id: blur
        width: 320
        height: Math.max(1, Math.round(320 * softened.tall / Math.max(1, softened.across)))
        readonly property Item source: softened.picture
        readonly property vector2d apart: Qt.vector2d(4.4 / softened.span, 4.4 / softened.span * softened.across / Math.max(1, softened.tall))
        fragmentShader: Qt.resolvedUrl("../common/soften.frag.qsb")
    }
}
