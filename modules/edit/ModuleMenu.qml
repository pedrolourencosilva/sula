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
    // Where it ends, at once: MenuHost goes there with the same spring as the lines, and they arrive together. The lines
    // that unfold keep their whole room in the layout, as in ContextMenu.
    implicitHeight: column.implicitHeight + 20 - Theme.menuRowHeight * (rises ? 0 : options.filter(one => one.under && !ModuleOptions.isOn(one.under)).length)
    readonly property bool rises: Place.bar === "bottom"   // it would grow upwards: the line is always there, as in ContextMenu
    property bool stays: false   // after a click in it: what was clicked stays under the pointer, though the piece changes size (MenuHost)
    readonly property var options: ModuleOptions.items[key] ?? []
    property int made: 0
    function before(index) {   // what is folded over a line
        let sum = made * 0;
        for (let i = 0; i < index; i++) sum += rows.itemAt(i)?.folded ?? 0;
        return sum;
    }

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
            id: rows
            model: menu.options
            onItemAdded: menu.made++
            onItemRemoved: menu.made++
            Item {   // its room
                id: slot
                required property var modelData
                required property int index
                readonly property bool nested: !!modelData.under
                readonly property real folded: height * (1 - Math.max(0, Math.min(1, unfold.value)))
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.menuRowHeight
                readonly property bool able: !nested || ModuleOptions.isOn(modelData.under)
                Spring { id: unfold; moves: true; target: slot.able || menu.rises ? 1 : 0 }
                Spring { id: lit; target: slot.able ? 1 : 0 }
                MenuRow {
                    id: line
                    readonly property var modelData: slot.modelData
                    x: slot.nested ? Theme.menuIndent : 0
                    y: -menu.before(slot.index)
                    width: slot.width - x
                    height: slot.height - slot.folded
                    visible: unfold.value > 0.01
                    clip: unfold.value < 1
                    opacity: unfold.veil() * Math.min(1, unfold.value)
                    icon: modelData.icon
                    text: modelData.name
                    color: BarTone.between(Theme.disabled, Theme.text, lit.value)
                    active: Arrange.option === modelData.option   // it was searched for
                    clickable: !slot.nested
                    tapSound: false
                    onChosen: {
                        if (slot.nested) return;
                        menu.stays = true;
                        const on = !ModuleOptions.isOn(modelData.option);
                        if (ModuleOptions.set(modelData.option, on)) Cove.toggle(on);
                    }
                    Stepper {
                        visible: slot.nested
                        enabled: slot.able
                        able: lit.value
                        anchors { right: parent.right; rightMargin: -4; verticalCenter: parent.verticalCenter }
                        value: slot.nested ? ModuleOptions[line.modelData.option] : 0
                        least: line.modelData.least ?? 0
                        most: line.modelData.most ?? 0
                        onChosen: value => { menu.stays = true; ModuleOptions.set(line.modelData.option, value); }
                    }
                    Switch {
                        visible: !slot.nested
                        anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                        on: !slot.nested && ModuleOptions.isOn(line.modelData.option)
                    }
                }
            }
        }
        MenuRow {
            Layout.topMargin: Theme.sectionGap - 2
            transform: Translate { y: -menu.before(rows.count) }
            icon: Icons.close
            text: "Remove from the bar"
            onChosen: menu.removed()
        }
    }
}
