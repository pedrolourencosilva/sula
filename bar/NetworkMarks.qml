import QtQuick
import QtQuick.Shapes
import qs.common

// What a network of the list shows at its end: a lock when it will ask for a password, and how strong it is. Thin lines and not
// the filled symbols of the rest (Pedro, 2026-12-24): there is one on each line, and full ones weighed more than the names.
Row {
    id: marks
    property bool locked: false
    property real strength: 0
    property color ink: Theme.dimmed
    readonly property int size: Theme.smallIconSize

    spacing: 6
    height: size + size % 2   // even, and in the middle of the text, as in Icon

    Drawing {
        visible: marks.locked
        Line { path: "M6.2 7.6H9.8Q11.5 7.6 11.5 9.3V11.7Q11.5 13.4 9.8 13.4H6.2Q4.5 13.4 4.5 11.7V9.3Q4.5 7.6 6.2 7.6ZM6 7.6V5.8A2 2 0 0 1 10 5.8V7.6"; strokeWidth: 1.3 }
    }
    Drawing {
        Line { path: "M8 13h.01"; strokeWidth: 2.4 }
        Line { path: "M4.75 9.75A4.6 4.6 0 0 1 11.25 9.75"; there: marks.strength >= 0.34 }
        Line { path: "M1.92 6.92A8.6 8.6 0 0 1 14.08 6.92"; there: marks.strength >= 0.67 }
    }

    component Drawing: Shape {   // on a grid of 16
        anchors { verticalCenter: parent.verticalCenter; verticalCenterOffset: -TextLine.rise; alignWhenCentered: false }
        width: marks.size
        height: marks.size
        preferredRendererType: Shape.CurveRenderer
    }
    component Line: ShapePath {
        id: line
        property string path: ""
        property bool there: true   // else it is only hinted at
        property Spring lit: Spring { target: line.there ? 1 : 0 }
        scale: Qt.size(marks.size / 16, marks.size / 16)
        strokeColor: Qt.alpha(marks.ink, marks.ink.a * (0.3 + 0.7 * Math.max(0, Math.min(1, lit.value))))
        strokeWidth: 1.5
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg { path: line.path }
    }
}
