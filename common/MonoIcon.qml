import QtQuick
import Quickshell.Widgets

// An app's icon, drawn in the colour of the bar's own icons.
Item {
    id: icon
    property string source: ""
    property color color: Theme.text
    property int size: Theme.iconSize
    property bool logo: false   // a logo: its outline, unless it is on a plate

    width: size
    height: size

    IconImage {   // read large, so the edges come out smooth
        id: original
        visible: false
        implicitSize: 64
        width: 64; height: 64
        source: icon.source
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(64, 64)
    }
    ShaderEffect {
        anchors.fill: parent
        property var source: original
        property color color: icon.color
        property real logo: icon.logo ? 1 : 0
        property real pixel: 1 / (width * Screen.devicePixelRatio)
        fragmentShader: Qt.resolvedUrl("mono.frag.qsb")
        layer.enabled: true   // kept, so it is worked out only when the icon changes
    }
}
