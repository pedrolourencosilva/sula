import QtQuick
import qs.common

// A text with a number in it (`count`), whose figures turn as in a counter when it goes up or down a little.
// All of them follow one spring, so another change on the way goes on from where they are. At rest it is one Label.
Item {
    id: counted
    property string text: ""
    property int count: -1   // -1 for none
    property color color: Theme.text
    property int fontWeight: Theme.normalWeight
    property bool toRight: false   // against its right side
    property bool held: false    // under the finger: it follows it at once
    readonly property alias font: whole.font

    readonly property bool turning: turn.running && at >= 0
    readonly property int at: count < 0 ? -1 : text.lastIndexOf(String(count))
    implicitWidth: turning ? parts.implicitWidth : whole.implicitWidth
    implicitHeight: whole.implicitHeight

    property int last: -1
    Component.onCompleted: last = count
    Spring {
        id: turn; moves: true
        target: Math.max(0, counted.count)
        onTargetChanged: {   // after the target, or it would snap to the former one
            // A big jump is another device or the first value, not a turn of the wheel
            if (counted.held || counted.last < 0 || Math.abs(target - counted.last) > 10) snap();
            counted.last = counted.count;
        }
    }

    Label {
        id: whole
        x: counted.toRight ? counted.width - width : 0
        visible: !counted.turning
        height: parent.height
        text: counted.text
        color: counted.color
        font.weight: counted.fontWeight
    }
    TextMetrics { id: figure; font: whole.font; text: "0" }
    Row {
        id: parts
        x: counted.toRight ? counted.width - width : 0
        visible: counted.turning
        height: parent.height
        Label {
            height: parent.height
            text: counted.turning ? counted.text.slice(0, counted.at) : ""
            color: counted.color
            font.weight: counted.fontWeight
        }
        Repeater {
            model: counted.turning ? 3 : 0
            Item {
                id: wheel
                required property int index
                readonly property real value: Math.max(0, turn.value)
                // A wheel moves on only while the one to its right goes from 9 to 0
                readonly property real tens: Math.floor(value / 10) + Math.max(0, value % 10 - 9)
                readonly property real place: index === 2 ? value : index === 1 ? tens
                    : Math.floor(value / 100) + Math.max(0, tens % 10 - 9)
                readonly property real part: place - Math.floor(place)
                readonly property int figureNow: Math.floor(place) % 10
                readonly property bool leading: index < 2 && place < 1   // no zeros at the start
                width: figure.advanceWidth * (index === 2 ? 1 : Math.min(1, place))
                height: parent.height
                component Figure: Label {
                    property real off   // from the middle: 1 is a whole figure below
                    height: wheel.height
                    anchors.right: parent.right
                    y: off * Theme.fontSize
                    opacity: Math.max(0, 1 - Math.abs(off) * 1.4)
                    visible: opacity > 0
                    color: counted.color
                    font.weight: counted.fontWeight
                }
                Figure { off: -wheel.part; text: wheel.leading ? "" : wheel.figureNow }
                Figure { off: 1 - wheel.part; text: (wheel.figureNow + 1) % 10 }
            }
        }
        Label {
            height: parent.height
            text: counted.turning ? counted.text.slice(counted.at + String(counted.count).length) : ""
            color: counted.color
            font.weight: counted.fontWeight
        }
    }
}
