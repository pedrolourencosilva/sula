import QtQuick
import qs.common

// Goes over the empty battery of SF Symbols, to fill it and add the bolt: the font only has
// the one with a bolt full. The numbers are measures of those symbols, in the units of the font.
Item {
    id: battery
    property int charge: 0   // percentage
    property color color: Theme.text

    readonly property real unit: Theme.fontSize / 2048
    readonly property real level: charge > 97 ? width : (451 + 2306 * charge / 100) * unit   // where the fill ends
    width: 3548 * unit

    Item {   // up to the level, the full one with its bolt
        width: battery.level
        height: parent.height
        clip: true
        Label {
            id: full
            height: parent.height
            text: "􀢋"
            color: battery.color
        }
    }
    Item {   // after it, only the bolt
        x: battery.level
        width: parent.width - x
        height: parent.height
        clip: true
        Label {
            x: 998 * battery.unit - parent.x
            y: full.baselineOffset - baselineOffset - 284 * battery.unit
            text: "􀋦"
            color: battery.color
            font.pixelSize: Theme.fontSize * 0.602
        }
    }
}
