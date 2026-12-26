import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

// The layouts of the keyboard; a click types in that one.
Item {
    id: menu
    signal chosen()
    implicitWidth: 280
    implicitHeight: column.implicitHeight + 20

    // The keys as wide as the widest, so that the names line up.
    property real widest: 0

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0
        Label {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.menuRowHeight
            text: "Keyboard layout"
            font.weight: Theme.strongWeight
        }
        Repeater {
            model: KeyLayout.layouts.length
            MenuRow {
                id: line
                required property int index
                readonly property bool current: index === KeyLayout.index
                lead: Component {
                    Item {
                        implicitWidth: menu.widest
                        implicitHeight: cap.implicitHeight
                        KeyCap {
                            id: cap
                            text: KeyLayout.layouts[line.index]?.code ?? ""
                            onImplicitWidthChanged: menu.widest = Math.max(menu.widest, implicitWidth)
                            Component.onCompleted: menu.widest = Math.max(menu.widest, implicitWidth)
                        }
                    }
                }
                text: KeyLayout.nameOf(index)
                color: current ? Theme.text : Theme.dimmed
                weight: current ? Theme.strongWeight : Theme.normalWeight
                onChosen: { KeyLayout.choose(index); menu.chosen(); }
            }
        }
    }
}
