import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.common

// The battery, lying down and filled to its level. While it charges a bolt cuts through it. Drawn here, as no font that
// everyone has carries it. Its middle is that of the figures beside it, as with `Icon`.
Item {
    id: battery
    property int charge: 0   // percentage
    property bool charging: false
    property color color: Theme.text
    readonly property int boltSize: 12
    readonly property int side: 1   // empty at each side, as the symbols of `Icon` have
    readonly property int long: 17
    readonly property int tall: 8
    readonly property real middle: height / 2 - (tall % 2 ? 0.5 : 0) - TextLine.rise

    implicitWidth: long + 3 + 2 * side   // with the tip
    implicitHeight: Theme.iconSize + Theme.iconSize % 2

    Item {
        id: body
        anchors.fill: parent
        visible: !battery.charging
        layer.enabled: battery.charging
        Rectangle {
            id: shell
            x: battery.side
            y: battery.middle - battery.tall / 2
            width: battery.long
            height: battery.tall
            radius: 2.7
            color: Qt.alpha(battery.color, 0.3 * battery.color.a)
        }
        Item {   // what is left, cut straight. Never less than a line, or an empty one looks broken
            x: shell.x
            y: shell.y
            width: Math.max(2, battery.long * Math.min(100, battery.charge) / 100)
            height: battery.tall
            clip: true
            Rectangle { width: shell.width; height: shell.height; radius: shell.radius; color: battery.color }
        }
        Rectangle {
            x: shell.x + battery.long + 1
            y: battery.middle - height / 2
            width: 1.5
            height: 3
            topRightRadius: 1.5
            bottomRightRadius: 1.5
            color: shell.color
        }
    }
    Loader {
        active: battery.charging
        anchors.fill: parent
        sourceComponent: Item {
            Item {   // what the bolt cuts
                id: hole
                anchors.fill: parent
                visible: false
                layer.enabled: true
                Bolt { around: 1 }
            }
            MultiEffect {
                anchors.fill: parent
                source: body
                maskEnabled: true
                maskInverted: true
                maskSource: hole
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
            Bolt {}
        }
    }

    component Bolt: Shape {
        id: bolt
        property real around: 0   // how much wider than the bolt
        readonly property real grid: battery.boltSize / 24
        x: battery.side + (battery.long - width) / 2
        y: battery.middle - height / 2
        width: battery.boltSize
        height: battery.boltSize
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: battery.color
            strokeColor: bolt.around > 0 ? "white" : "transparent"
            strokeWidth: bolt.around > 0 ? 2 * bolt.around : -1
            joinStyle: ShapePath.RoundJoin
            scale: Qt.size(bolt.grid, bolt.grid)
            PathSvg { path: Icons.bolt }
        }
    }
}
