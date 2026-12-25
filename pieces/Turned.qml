import QtQuick
import qs.common

// Turns a drawing made as if the bar were on top to the side where it is. Inside, x goes along the bar and y away from
// it. For glass and lines, never for text, which it would mirror.
Item {
    id: turned
    property string side: Place.bar
    readonly property real w: parent?.width ?? 0
    readonly property real h: parent?.height ?? 0
    width: Place.isUpright(side) ? h : w
    height: Place.isUpright(side) ? w : h
    transform: Matrix4x4 {
        matrix: {
            switch (turned.side) {
            case "bottom": return Qt.matrix4x4(1, 0, 0, 0,  0, -1, 0, turned.h,  0, 0, 1, 0,  0, 0, 0, 1);
            case "left": return Qt.matrix4x4(0, 1, 0, 0,  1, 0, 0, 0,  0, 0, 1, 0,  0, 0, 0, 1);
            case "right": return Qt.matrix4x4(0, -1, 0, turned.w,  1, 0, 0, 0,  0, 0, 1, 0,  0, 0, 0, 1);
            default: return Qt.matrix4x4();
            }
        }
    }
}
