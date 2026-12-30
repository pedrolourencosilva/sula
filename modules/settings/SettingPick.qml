import QtQuick
import qs.common
import qs.common.state
import qs.pieces
import qs.services

// A choice of a few short words, all on the line: one click. With more than four, or long ones, SettingChoice. The outline
// slides to the chosen one, as in the pictures (PictureChoice).
SettingLine {
    id: line
    property var options: []   // names, or { value, name }
    property var current       // the value now. One set outside sula may not be among the names: it is shown too
    readonly property var all: options.map(o => typeof o === "string" ? { value: o, name: o } : o)
        .concat(typeof options[0] === "string" && current && !options.includes(current) ? [{ value: current, name: current }] : [])
    signal decided(var value)
    clickable: false

    Item {
        id: row
        width: buttons.width
        height: buttons.height
        Row {
            id: buttons
            spacing: 8
            Repeater {
                id: answers
                model: line.all
                Rectangle {
                    id: answer
                    required property var modelData
                    readonly property bool on: modelData.value === line.current
                    property bool picked: false   // for the arrows (MenuKeys)
                    readonly property bool takesKeys: true
                    readonly property bool pointed: mouse.containsMouse && !Menus.keyed || picked
                    function press() {
                        if (on) return;
                        Cove.tap();
                        line.decided(modelData.value);
                    }
                    width: name.implicitWidth + 24
                    height: Theme.settingsButton
                    radius: Theme.settingsButtonRadius
                    color: Theme.settingsTileColor
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: Theme.highlight
                        opacity: glow.value * 0.6
                        QuickSpring { id: glow; quick: true; target: answer.on || answer.pointed ? 1 : 0 }
                    }
                    Label {
                        id: name
                        anchors.centerIn: parent
                        text: answer.modelData.name
                        color: BarTone.lit(glow.value)
                        scale: push.factor
                        opacity: push.shade
                    }
                    PressSpring { id: push; held: mouse.pressed; contentSize: name.implicitWidth }
                    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: answer.press() }
                    PickRing { on: answer.picked }
                }
            }
        }
        Rectangle {
            id: outline
            readonly property Item to: answers.count > 0 ? answers.itemAt(line.all.findIndex(o => o.value === line.current)) : null
            visible: to !== null
            x: place.value
            width: wide.value
            height: parent.height
            radius: Theme.settingsButtonRadius
            color: "transparent"
            border { width: 2; color: Theme.text }
            Spring { id: place; moves: true; target: outline.to?.x ?? 0 }
            Spring { id: wide; moves: true; target: outline.to?.width ?? 0 }
        }
    }
}
