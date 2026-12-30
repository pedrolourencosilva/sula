import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services
import qs.common.state

// A choice of looks: each answer is a picture with its name in it. The outline slides to the chosen one.
Item {
    id: choice
    property string text: ""
    property var options: []   // { value, name } and either `color`, `art` (a component to draw) or `plate` (one that is the whole box)
    property string value: ""
    property int pictureHeight: Theme.settingsPicture
    property bool usable: true   // false: nothing behind it yet; drawn faded
    enabled: usable
    opacity: usable ? 1 : Theme.disabled.a
    signal chosen(string value)

    readonly property int gap: pictureHeight > 40 ? Theme.settingsTileGap : 8
    readonly property real cell: (width - gap * (options.length - 1)) / options.length

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.alignment: Qt.AlignTop
    implicitHeight: (text === "" ? 0 : title.height + 10) + pictureHeight

    Label {
        id: title
        text: choice.text
        font.pixelSize: Theme.largeFontSize
        font.weight: Theme.strongWeight
    }
    Item {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: choice.pictureHeight

        Repeater {
            model: choice.options
            Rectangle {
                id: answer
                required property var modelData
                required property int index
                readonly property bool on: modelData.value === choice.value
                property bool picked: false   // for the arrows (MenuKeys)
                readonly property bool takesKeys: true
                readonly property bool pointed: mouse.containsMouse && !Menus.keyed || picked
                function press() {
                    if (on) return;
                    Cove.tap();
                    choice.chosen(modelData.value);
                }
                x: index * (choice.cell + choice.gap)
                width: choice.cell
                height: parent.height
                radius: choice.pictureHeight > 40 ? Theme.menuRadius : Theme.settingsRadius
                color: modelData.plate ? "transparent" : modelData.color ?? Theme.settingsTileColor
                border { width: modelData.color ? 1 : 0; color: Theme.hairline }   // a colour can be that of the glass under it

                Loader {
                    anchors.fill: parent
                    sourceComponent: answer.modelData.plate ?? null
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Theme.highlight
                    opacity: glow.value * 0.6
                    QuickSpring { id: glow; quick: true; target: answer.pointed || answer.on && !answer.modelData.color ? 1 : 0 }
                }
                Item {
                    anchors.fill: parent
                    scale: push.factor
                    opacity: push.shade
                    Loader {
                        width: parent.width
                        height: name.y
                        sourceComponent: answer.modelData.art ?? null
                    }
                    Label {
                        id: name
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: answer.modelData.art || answer.modelData.color || answer.modelData.plate ? parent.height - height - 8 : (parent.height - height) / 2
                        text: answer.modelData.name
                        color: BarTone.lit(named.value)
                        QuickSpring { id: named; quick: true; target: answer.on || answer.pointed ? 1 : 0 }
                    }
                }
                PressSpring { id: push; held: mouse.pressed; contentSize: name.implicitWidth }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: answer.press()
                }
                PickRing { on: answer.picked }
            }
        }
        Rectangle {
            id: outline
            readonly property int at: choice.options.findIndex(o => o.value === choice.value)
            visible: at >= 0
            x: slide.value * (choice.cell + choice.gap)
            width: choice.cell
            height: parent.height
            radius: choice.pictureHeight > 40 ? Theme.menuRadius : Theme.settingsRadius
            color: "transparent"
            border { width: 2; color: Theme.text }
            Spring { id: slide; moves: true; target: Math.max(0, outline.at) }
        }
    }
}
