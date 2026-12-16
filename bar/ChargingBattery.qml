import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.common

// The battery while it charges: SF Symbols only has it full, so the empty one is filled up to
// the level and the bolt cuts through it. The numbers are measures of the symbol, in the units of the font.
Item {
    id: battery
    property int charge: 0   // percentage
    property color color: Ink.of(this).text
    readonly property int boltSize: 14

    readonly property real unit: Theme.fontSize / 2048
    implicitWidth: Math.round(room.advanceWidth) + 2   // with the same gap to the number as the other symbols
    TextMetrics { id: room; font: empty.font; text: empty.text }

    Item {   // without the bolt
        id: body
        width: battery.implicitWidth
        height: parent.height
        visible: false
        layer.enabled: true
        Label {
            id: empty
            height: parent.height
            text: "􀛪"
            color: battery.color
        }
        Item {
            width: (451 + 2306 * battery.charge / 100) * battery.unit
            height: parent.height
            clip: true
            Label { height: parent.height; text: "􀛨"; color: battery.color }
        }
    }
    Item {   // what the bolt cuts
        id: hole
        width: body.width
        height: body.height
        visible: false
        layer.enabled: true
        Bolt { around: 1 }
    }
    MultiEffect {
        anchors.fill: body
        source: body
        maskEnabled: true
        maskInverted: true
        maskSource: hole
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    Bolt {}

    component Bolt: Shape {
        property real around: 0   // how much wider than the bolt
        readonly property real grid: battery.boltSize / 24
        x: 1604 * battery.unit - width / 2
        y: empty.baselineOffset - 722 * battery.unit - height / 2
        width: battery.boltSize
        height: battery.boltSize
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: battery.color
            strokeColor: around > 0 ? "white" : "transparent"
            strokeWidth: around > 0 ? 2 * around : -1
            joinStyle: ShapePath.RoundJoin
            scale: Qt.size(grid, grid)
            PathSvg { path: Icons.bolt }
        }
    }
}
