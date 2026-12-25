import QtQuick
import QtQuick.Shapes
import qs.common
import qs.pieces

// A small screen, with the bar hinted and what is being placed in white. What hangs from the bar is
// drawn joined to it, with the curves of the menus; beside an upright one, notices are loose.
Item {
    id: screen
    property string shows: "notice"   // "notice", "menu", "window", or the side of the "bar" or the "dock"
    property string side: Place.bar
    property real at: 0               // of a notice: left, centre, right
    readonly property real bar: 6
    readonly property real turn: 5
    readonly property bool placed: shows === "bar" || shows === "dock"
    readonly property bool menu: shows === "menu"
    readonly property bool upright: Place.isUpright(side)
    readonly property real l: !menu ? 5 + at * (84 - 10 - 32) : upright ? 10 : 18
    readonly property real r: l + (!menu ? 32 : upright ? 30 : 48)
    readonly property real b: !menu ? 24 : upright ? 48 : 39

    Rectangle {
        anchors.centerIn: parent
        width: 84; height: 50; radius: 6
        color: Theme.settingsTileColor
        Turned {
            side: screen.side
            Rectangle {
                visible: screen.shows !== "dock"
                width: parent.width; height: screen.bar; topLeftRadius: 6; topRightRadius: 6
                color: screen.placed ? Theme.text : Qt.alpha(Theme.text, 0.35)
            }
            Rectangle {
                visible: screen.shows === "dock"
                x: (parent.width - width) / 2; y: 3
                width: 30; height: 7; radius: 3
                color: Theme.text
            }
            Shape {
                visible: screen.menu || screen.shows === "notice" && !screen.upright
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
        }
        Rectangle {
            visible: screen.shows === "notice" && screen.upright
            readonly property real from: screen.side === "left" ? screen.bar + 4 : 4
            x: from + screen.at * (parent.width - screen.bar - 8 - width)
            y: 4; width: 32; height: 16; radius: 5
            color: Theme.text
        }
        Rectangle { visible: screen.shows === "window"; x: 20; y: 14; width: 44; height: 28; radius: 5; color: Theme.text }
    }
}
