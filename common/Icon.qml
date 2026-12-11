import QtQuick
import QtQuick.Shapes

// One of the shapes in Icons.
Shape {
    id: icon
    property string path: ""
    property color color: Theme.text
    property int size: Theme.iconSize
    property real trim: 0   // empty grid units to cut from each side, for narrow shapes

    width: size * (24 - 2 * trim) / 24
    height: size   // explicit: Shape derives its implicit size from the path
    preferredRendererType: Shape.CurveRenderer

    transform: Translate { x: -icon.trim * icon.size / 24 }

    ShapePath {
        fillColor: icon.color
        fillRule: ShapePath.WindingFill
        strokeWidth: -1
        scale: Qt.size(icon.size / 24, icon.size / 24)
        PathSvg { path: icon.path }
    }
}
