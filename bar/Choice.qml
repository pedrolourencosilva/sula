import QtQuick
import QtQuick.Layouts
import qs.common

// A line with a few answers side by side, all in sight. The mark slides to the chosen one.
Item {
    id: choice
    property string text: ""
    property var options: []   // { value, name }
    property string value: ""
    signal chosen(string value)

    readonly property Item current: {
        for (let i = 0; i < answers.count; i++) if (choice.options[i]?.value === value) return answers.itemAt(i);
        return null;
    }

    Layout.fillWidth: true
    implicitHeight: Theme.menuRowHeight

    Label {
        anchors { left: parent.left; right: track.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        text: choice.text
        elide: Text.ElideRight
    }
    Rectangle {
        id: track
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: row.width + 4
        height: 24
        radius: 7
        color: Theme.hairline

        Rectangle {
            visible: choice.current !== null
            x: row.x + left.value
            y: 2
            width: size.value
            height: parent.height - 4
            radius: 5
            color: Theme.highlight
            Spring { id: left; target: choice.current?.x ?? 0 }
            Spring { id: size; target: choice.current?.width ?? 0 }
        }
        Row {
            id: row
            x: 2
            height: parent.height
            Repeater {
                id: answers
                model: choice.options
                Item {
                    id: answer
                    required property var modelData
                    readonly property bool on: modelData.value === choice.value
                    width: Math.ceil(name.implicitWidth) + 20
                    height: row.height
                    Label {
                        id: name
                        anchors.centerIn: parent
                        text: answer.modelData.name
                        color: answer.on || mouse.containsMouse ? Theme.text : Theme.dimmed
                        scale: push.factor
                    }
                    PressSpring { id: push; held: mouse.pressed; contentSize: name.implicitWidth }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (answer.on) return;
                            Cove.tap();
                            choice.chosen(answer.modelData.value);
                        }
                    }
                }
            }
        }
    }
}
