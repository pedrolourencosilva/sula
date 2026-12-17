import QtQuick
import QtQuick.Shapes
import qs.common

// A small screen, with the bar hinted and what is being placed in white. What hangs from the bar is
// drawn joined to it, with the curves of the menus.
Item {
    id: screen
    property string shows: "menu"   // "menu" or "window"
    readonly property real bar: 6
    readonly property real turn: 5
    readonly property real l: 18
    readonly property real r: 66
    readonly property real b: 39

    Rectangle {
        anchors.centerIn: parent
        width: 84; height: 50; radius: 6
        color: Theme.settingsTileColor
        Rectangle { width: parent.width; height: screen.bar; topLeftRadius: 6; topRightRadius: 6; color: Qt.alpha(Theme.text, 0.35) }
        Shape {
            visible: screen.shows === "menu"
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: Theme.text
                startX: screen.l - screen.turn
                startY: screen.bar
                PathQuad { controlX: screen.l; controlY: screen.bar; x: screen.l; y: screen.bar + screen.turn }
                PathLine { x: screen.l; y: screen.b - screen.turn }
                PathQuad { controlX: screen.l; controlY: screen.b; x: screen.l + screen.turn; y: screen.b }
                PathLine { x: screen.r - screen.turn; y: screen.b }
                PathQuad { controlX: screen.r; controlY: screen.b; x: screen.r; y: screen.b - screen.turn }
                PathLine { x: screen.r; y: screen.bar + screen.turn }
                PathQuad { controlX: screen.r; controlY: screen.bar; x: screen.r + screen.turn; y: screen.bar }
            }
        }
        Rectangle { visible: screen.shows === "window"; x: 20; y: 14; width: 44; height: 28; radius: 5; color: Theme.text }
    }
}
