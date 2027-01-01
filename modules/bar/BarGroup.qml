import QtQuick
import qs.common
import qs.modules.menus

// Pieces of the bar that open the same menu, as one button: one highlight, one label, one press. The pieces are
// BarItems that only show; the menu hangs from the middle of them all.
Item {
    id: group
    required property MenuHost menus
    required property Component menu
    default property alias parts: line.data
    property alias tooltip: button.tooltip
    readonly property color barInk: parent?.barInk ?? Theme.text
    readonly property bool barLit: parent?.barLit ?? false

    visible: line.children.some(part => part.present)
    implicitWidth: line.implicitWidth
    implicitHeight: line.implicitHeight

    BarItem {
        id: button
        anchors.fill: parent
        visible: true   // it has nothing of its own
        active: group.menus.openItem === group
        onLeftPressed: group.menus.prepare(group, group.menu)
        onLeftClicked: group.menus.toggle(group, group.menu)
    }
    PressSpring { id: push; held: button.pressed; contentSize: Place.upright ? line.implicitHeight : line.implicitWidth }
    Grid {   // one line, or one column on an upright bar
        id: line
        readonly property color barInk: group.barInk
        columns: Place.upright ? 1 : 1000
        enabled: false   // the pointer is the button's
        scale: push.factor
        opacity: push.shade
    }
}
