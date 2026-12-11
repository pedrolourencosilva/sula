import QtQuick
import QtQuick.Shapes
import qs.common

// The glass that hangs from the bar, with its outline. Its top edge is the item's.
Item {
    id: glass
    property real l: 0   // left edge
    property real r: 0   // right edge
    property real b: 0   // bottom edge
    property real c: 0   // radius of the corners

    Shape {
        anchors.fill: parent
        // Hard edges on purpose: Hyprland's blur is all or nothing per pixel, so a
        // soft edge would leave bright dots along the corners. The outline hides it.
        preferredRendererType: Shape.GeometryRenderer

        ShapePath {   // starts as the bar's glass, gets denser so text stays readable
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: Math.max(1, glass.b)
                GradientStop { position: 0; color: Theme.background }
                GradientStop { position: 1; color: Theme.menuGlass }
            }
            startX: glass.l - glass.c; startY: 0
            PathQuad { controlX: glass.l; controlY: 0; x: glass.l; y: glass.c }
            PathLine { x: glass.l; y: glass.b - glass.c }
            PathQuad { controlX: glass.l; controlY: glass.b; x: glass.l + glass.c; y: glass.b }
            PathLine { x: glass.r - glass.c; y: glass.b }
            PathQuad { controlX: glass.r; controlY: glass.b; x: glass.r; y: glass.b - glass.c }
            PathLine { x: glass.r; y: glass.c }
            PathQuad { controlX: glass.r; controlY: 0; x: glass.r + glass.c; y: 0 }
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {   // the outline continues the bar's bottom line
            strokeWidth: 1
            strokeColor: Theme.hairline
            fillColor: "transparent"
            startX: glass.l - glass.c; startY: -0.5
            PathQuad { controlX: glass.l; controlY: -0.5; x: glass.l; y: glass.c }
            PathLine { x: glass.l; y: glass.b - glass.c }
            PathQuad { controlX: glass.l; controlY: glass.b; x: glass.l + glass.c; y: glass.b }
            PathLine { x: glass.r - glass.c; y: glass.b }
            PathQuad { controlX: glass.r; controlY: glass.b; x: glass.r; y: glass.b - glass.c }
            PathLine { x: glass.r; y: glass.c }
            PathQuad { controlX: glass.r; controlY: -0.5; x: glass.r + glass.c; y: -0.5 }
        }
    }
}
