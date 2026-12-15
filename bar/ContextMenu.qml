import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common

// A command or a few, offered at the pointer. Opened by a right click inside a menu.
PopupWindow {
    id: menu

    property Item area: null   // what `show` coordinates are relative to
    property string text: ""
    property var commands: [text]   // when there is more than one; an empty one is a gap
    property bool up: false   // opens upwards
    property bool open: false
    property real fade: 1   // of the menu it belongs to, when there is one: they go together
    signal chosen(string command)

    property point at
    function show(x, y) { Cove.tap(); at = Qt.point(Math.round(x), Math.round(y)); open = true; }

    Spring { id: reveal; target: menu.open ? 1 : 0 }

    visible: open || reveal.value > 0.005
    color: "transparent"
    anchor.item: area
    anchor.rect { x: menu.at.x; y: menu.at.y; width: 1; height: 1 }
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: (up ? Edges.Top : Edges.Bottom) | Edges.Right
    anchor.adjustment: PopupAdjustment.Slide
    implicitWidth: Math.ceil(lines.implicitWidth) + 12
    implicitHeight: lines.implicitHeight + 12

    ClickGuard {}
    PopupGlass {
        anchors.fill: parent
        opacity: Math.max(0, Math.min(1, reveal.value)) * menu.fade
        scale: 0.96 + 0.04 * reveal.value
        transformOrigin: menu.up ? Item.BottomLeft : Item.TopLeft

        ColumnLayout {
            id: lines
            x: 6; y: 6
            spacing: 0
            Repeater {
                model: menu.commands
                Item {
                    id: line
                    required property string modelData
                    Layout.fillWidth: true
                    implicitWidth: label.implicitWidth + 20
                    implicitHeight: modelData ? 26 : 8

                    Rectangle {
                        id: pressHighlight
                        anchors.fill: parent
                        radius: 7
                        color: Theme.highlight
                        opacity: glow.value
                        transform: Scale {
                            origin.y: pressHighlight.height / 2
                            yScale: push.factor
                        }
                        PressSpring { id: push; held: mouse.pressed; heldScale: Theme.menuPressScale }
                        Spring { id: glow; target: mouse.containsMouse ? 1 : 0 }
                    }
                    Label { id: label; x: 10; height: parent.height; text: line.modelData }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        enabled: menu.open && line.modelData !== ""
                        hoverEnabled: true
                        onClicked: { Cove.tap(); menu.chosen(line.modelData); menu.open = false; }
                    }
                }
            }
        }
    }
}
