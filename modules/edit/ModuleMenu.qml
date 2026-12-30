import QtQuick
import QtQuick.Layouts
import qs.common
import qs.modules.menus
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// The settings of one piece of the bar, in a menu that hangs from it while the bar is edited.
Item {
    id: menu
    property string key: ""   // which piece, taken as the menu is made: it keeps it while it fades
    // CPU and graphics are read while this menu is up, shown or not: switching one on then brings it
    // at once, number and all.
    property var reading: []
    Component.onCompleted: {
        key = Arrange.selected;
        if (key === "stats") reading = [Sensors.acquire("cpu"), Sensors.acquire("gpu")];
    }
    Component.onDestruction: { for (const release of reading) release(); }

    property bool stays: false   // after a click in it: what was clicked stays under the pointer, though the piece changes size (MenuHost)
    signal removed()
    implicitWidth: (ModuleOptions.items[key] ?? []).some(one => one.count) ? Theme.menuRowHeight * 11 : 260   // room for a number
    implicitHeight: column.implicitHeight + 20

    ColumnLayout {
        id: column
        x: 16
        y: 10
        width: parent.width - 32
        spacing: 0
        Label {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.menuRowHeight
            text: Arrange.names[menu.key] ?? ""
            font.weight: Theme.strongWeight
        }
        Repeater {
            model: ModuleOptions.items[menu.key] ?? []
            MenuRow {
                id: line
                required property var modelData
                icon: modelData.icon
                text: modelData.name
                active: Arrange.option === modelData.option   // it was searched for
                tapSound: false
                onChosen: {
                    menu.stays = true;
                    const on = !ModuleOptions.isOn(modelData.option);
                    if (ModuleOptions.set(modelData.option, on)) Cove.toggle(on);
                }
                readonly property var step: modelData.count && ModuleOptions.isOn(modelData.option) ? by => stepper.item.step(by) : null   // the arrows (MenuKeys)
                Loader {
                    id: stepper
                    active: !!line.modelData.count
                    anchors { right: parent.right; rightMargin: 2 + 30 + 6; verticalCenter: parent.verticalCenter }
                    sourceComponent: Stepper {
                        readonly property var count: line.modelData.count
                        shown: ModuleOptions.isOn(line.modelData.option)
                        value: ModuleOptions[count.option]
                        least: count.least
                        most: count.most
                        onChosen: value => { menu.stays = true; ModuleOptions.set(count.option, value); }
                    }
                }
                Switch {
                    anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                    on: ModuleOptions.isOn(line.modelData.option)
                    onFlipped: line.press()
                }
            }
        }
        MenuRow {
            visible: menu.key !== "mark"   // it stays in the bar
            Layout.topMargin: Theme.sectionGap - 2
            icon: Icons.close
            text: "Remove from the bar"
            onChosen: menu.removed()
        }
    }
}
