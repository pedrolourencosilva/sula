import QtQuick
import qs.common
import qs.pieces

// A group of a menu that is joined to the bar: a bar of glass inside its glass (common/inlay.frag). Off the bar the groups are plates
// of the glass itself (`plates` of MenuHost) and this goes away.
Item {
    id: inlay
    property HangGlass pane: null
    property point place            // where this is on the screen
    readonly property bool glassy: !Theme.strong && pane !== null && pane.loaded > 0
    visible: opacity > 0

    Rectangle {
        anchors.fill: parent
        visible: !inlay.glassy
        radius: Theme.controlTileRadius
        color: Theme.controlBar
        border { width: Theme.strong ? 1 : 0; color: Theme.outline }
    }
    ShaderEffect {
        id: lit
        anchors.fill: parent
        visible: inlay.glassy
        readonly property HangGlass pane: inlay.pane
        readonly property real density: Screen.devicePixelRatio
        readonly property real corner: Theme.controlTileRadius
        readonly property real pale: Math.max(0, Math.min(1, paling.value))
        Spring { id: paling; target: Theme.lightGlass ? 1 : 0 }
        readonly property real shown: pane?.shown ?? 0
        readonly property real joined: pane?.detached ? 0 : 1
        readonly property real blend: Theme.liquidBlend
        readonly property real dark: pane?.opticName === "dark" ? 1 : 0
        readonly property size size: Qt.size(width, height)
        readonly property point place: inlay.place
        readonly property vector3d far: {
            if (!pane) return Qt.vector3d(0, 0, 0);
            const w = pane.screen.width, h = pane.screen.height;
            const zero = Place.awayOf(pane.side, 0, 0, w, h);
            return Qt.vector3d(zero - pane.base, Place.awayOf(pane.side, 1, 0, w, h) - zero, Place.awayOf(pane.side, 0, 1, w, h) - zero);
        }
        readonly property vector4d wall: pane ? pane.wallOf(pane.source, "top", 0) : Qt.vector4d(0, 0, 0, 0)
        readonly property vector4d view: pane ? Qt.vector4d(0, 0, 1 / pane.screen.width, 1 / pane.screen.height) : Qt.vector4d(0, 0, 0, 0)
        readonly property color tint: pane?.tint ?? "transparent"
        readonly property color stain: pane?.opticName === "tinted" ? pane.stain : "transparent"
        readonly property Item source: pane?.source ?? null
        readonly property Item screenshot: pane?.screenshot ?? source
        fragmentShader: Qt.resolvedUrl("../../common/inlay.frag.qsb")
    }
}
