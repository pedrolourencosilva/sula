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

    signal removed()
    implicitWidth: 260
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
                readonly property bool nested: !!modelData.under
                readonly property bool there: !nested || ModuleOptions.isOn(modelData.under)
                clickable: !nested
                Layout.leftMargin: nested ? Theme.menuIndent : 0
                Layout.preferredHeight: Theme.menuRowHeight * Math.max(0, unfold.value)
                visible: unfold.value > 0.01
                clip: unfold.value < 1
                opacity: unfold.veil() * Math.min(1, unfold.value)
                Spring { id: unfold; moves: true; target: line.there ? 1 : 0 }
                tapSound: false
                onChosen: {
                    if (nested) return;
                    const on = !ModuleOptions.isOn(modelData.option);
                    if (ModuleOptions.set(modelData.option, on)) Cove.toggle(on);
                }
                Stepper {
                    visible: line.nested
                    anchors { right: parent.right; rightMargin: -4; verticalCenter: parent.verticalCenter }
                    value: line.nested ? ModuleOptions[line.modelData.option] : 0
                    least: line.modelData.least ?? 0
                    most: line.modelData.most ?? 0
                    onChosen: value => ModuleOptions.set(line.modelData.option, value)
                }
                Switch {
                    visible: !line.nested
                    anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                    on: !line.nested && ModuleOptions.isOn(line.modelData.option)
                }
            }
        }
        MenuRow {
            Layout.topMargin: Theme.sectionGap - 2
            icon: Icons.close
            text: "Remove from the bar"
            onChosen: menu.removed()
        }
    }
}
