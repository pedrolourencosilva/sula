import QtQuick
import qs.common
import qs.pieces

// The lit glass of the control centre: the tiles that are off, and the bar with the power actions. One light for all of it, from the corner of `sheet`.
ShaderEffect {
    id: lit
    property HangGlass pane: null   // the glass of the menu; nothing is drawn right before `pane.loaded`
    property rect sheet             // on the screen, from the first tile to the end of the bar
    property point place            // where this is on the screen
    property real hot: 0
    readonly property real density: Screen.devicePixelRatio
    readonly property real corner: Theme.controlTileRadius
    readonly property real pale: Math.max(0, Math.min(1, paling.value))
    readonly property real night: Math.max(0, Math.min(1, darkening.value))
    Spring { id: paling; target: Theme.lightGlass ? 1 : 0 }   // another material comes in with the glass
    Spring { id: darkening; target: lit.pane?.opticName === "dark" ? 1 : 0 }
    readonly property real come: pane?.before ? pane.come : 1
    readonly property real shown: pane?.shown ?? 0
    readonly property real joined: pane?.detached ? 0 : 1
    readonly property real blend: Theme.liquidBlend
    readonly property size size: Qt.size(width, height)
    readonly property vector4d whole: Qt.vector4d(sheet.x, sheet.y, Math.max(1, sheet.width), Math.max(1, sheet.height))
    readonly property vector3d far: {
        if (!pane) return Qt.vector3d(0, 0, 0);
        const w = pane.screen.width, h = pane.screen.height;
        const zero = Place.awayOf(pane.side, 0, 0, w, h);
        return Qt.vector3d(zero - pane.base, Place.awayOf(pane.side, 1, 0, w, h) - zero, Place.awayOf(pane.side, 0, 1, w, h) - zero);
    }
    readonly property vector4d wall: pane ? pane.wallOf(pane.source, "top", 0) : Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d wallBefore: pane?.before ? pane.wallOf(pane.before, "top", 0) : Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d view: pane ? Qt.vector4d(0, 0, 1 / pane.screen.width, 1 / pane.screen.height) : Qt.vector4d(0, 0, 0, 0)
    readonly property color tint: pane?.tint ?? "transparent"
    readonly property color stain: pane?.opticName === "tinted" ? pane.stain : "transparent"
    readonly property Item source: pane?.source ?? null
    readonly property Item before: pane?.before ?? source
    readonly property Item screenshot: pane?.screenshot ?? source
    fragmentShader: Qt.resolvedUrl("../../common/tile.frag.qsb")
}
