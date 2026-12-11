import QtQuick
import Quickshell
import qs.common

// One command, offered at the pointer. Opened by a right click inside a menu.
PopupWindow {
    id: menu

    property Item area: null   // what `show` coordinates are relative to
    property string text: ""
    property bool open: false
    signal chosen()

    property point at
    function show(x, y) { at = Qt.point(Math.round(x), Math.round(y)); open = true; }

    Spring { id: reveal; target: menu.open ? 1 : 0 }

    visible: open || reveal.value > 0.005
    color: "transparent"
    anchor.item: area
    anchor.rect { x: menu.at.x; y: menu.at.y; width: 1; height: 1 }
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: Edges.Bottom | Edges.Right
    anchor.adjustment: PopupAdjustment.Slide
    implicitWidth: Math.ceil(label.implicitWidth) + 32
    implicitHeight: 38

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: Theme.menuPopup
        border { width: 1; color: Theme.outline }
        opacity: Math.max(0, Math.min(1, reveal.value))
        scale: 0.96 + 0.04 * reveal.value
        transformOrigin: Item.TopLeft

        Rectangle {
            anchors { fill: parent; margins: 6 }
            radius: 7
            color: Theme.highlight
            opacity: glow.value
            Spring { id: glow; target: mouse.containsMouse ? 1 : 0 }
        }
        Label { id: label; x: 16; height: parent.height; text: menu.text }
        MouseArea {
            id: mouse
            anchors { fill: parent; margins: 6 }
            enabled: menu.open
            hoverEnabled: true
            onClicked: { menu.chosen(); menu.open = false; }
        }
    }
}
