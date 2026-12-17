import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.common

// The switch, the devices connected, and a line that opens the list of the others.
Item {
    id: menu

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled ?? false
    // All that the two lists depend on, so that they are arranged again when it changes.
    readonly property var seen: Bluetooth.devices.values.map(d => [d.connected, d.paired, d.blocked, d.deviceName, d.icon])
    property var shown: []    // devices with a line of their own
    property var others: []   // devices in the list

    property bool choosing: false   // the list is open
    property var clicked: null      // device whose right-click menu is open
    readonly property var popup: contextMenu   // read by MenuHost

    implicitWidth: 280
    implicitHeight: column.implicitHeight + 20

    Component.onCompleted: arrange()
    Component.onDestruction: BluetoothLink.wanted = false
    onSeenChanged: arrange()
    onChoosingChanged: {
        if (choosing) others = [];
        arrange();
        BluetoothLink.wanted = choosing;
    }
    onOnChanged: {
        if (!on) choosing = false;
        else { shown = []; arrange(); }
    }

    // Phones, computers and keyboards pair with a code, and Quickshell cannot show one yet.
    function canPair(device) {
        return device.deviceName !== "" && !device.blocked && !/^(phone|computer|input-keyboard)/.test(device.icon);
    }

    // Devices keep their place while they can be seen, so nothing moves under the pointer:
    // one connected from the list only leaves it when the list closes.
    function arrange() {
        const all = Bluetooth.devices.values;
        const byName = (a, b) => (b.paired - a.paired) || a.name.localeCompare(b.name);
        const top = shown.filter(d => all.includes(d) && (d.paired || d.connected));
        const fresh = all.filter(d => d.connected && !top.includes(d) && !(choosing && others.includes(d)));
        shown = top.concat(fresh.sort(byName));

        const rest = all.filter(d => !shown.includes(d) && (d.paired || (choosing ? canPair(d) : others.includes(d))));
        const kept = others.filter(d => rest.includes(d));
        others = kept.concat(rest.filter(d => !kept.includes(d)).sort(byName));
    }

    function iconOf(device) {
        const type = device?.icon ?? "";
        return /^audio-head/.test(type) ? Icons.headphones
            : /^audio/.test(type) ? Icons.speaker
            : /^input-(mouse|tablet)/.test(type) ? Icons.mouse
            : /^input-keyboard/.test(type) ? Icons.keyboard
            : /^input-gaming/.test(type) ? Icons.gamepad
            : /^phone/.test(type) ? Icons.phone
            : /^computer/.test(type) ? Icons.computer
            : Icons.bluetooth;
    }

    function offer(device, row, x, y) {
        const commands = [];
        if (device?.connected) commands.push("Disconnect");
        if (device?.paired) commands.push("Forget This Device");
        if (commands.length === 0) return;
        contextMenu.commands = commands;
        clicked = device;
        contextMenu.title = device.name;
        const p = row.mapToItem(menu, x, y);
        contextMenu.show(p.x, p.y);
    }

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0

        MenuRow {
            icon: menu.on ? Icons.bluetooth : Icons.bluetoothOff
            text: "Bluetooth"
            tapSound: false
            onChosen: if (menu.adapter) {
                Cove.toggle(!menu.on);
                menu.adapter.enabled = !menu.adapter.enabled;
            }
            Switch {
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                on: menu.on
            }
        }
        Unfold {   // connected
            id: connected
            open: menu.on && menu.shown.length > 0
            contentHeight: Theme.sectionGap - 2 + menu.shown.length * Theme.menuRowHeight

            ColumnLayout {
                x: 8; y: Theme.sectionGap - 2
                width: parent.width - 16
                spacing: 0
                Repeater {
                    model: ScriptModel { values: menu.shown }
                    DeviceRow {
                        icon: menu.iconOf(device)
                        color: device?.connected ? Theme.text : Theme.dimmed
                    }
                }
            }
        }
        Unfold {
            id: line
            transform: Translate { y: connected.offset }
            open: menu.on
            contentHeight: Theme.sectionGap - 2 + Theme.menuRowHeight

            MenuRow {
                x: 8; y: Theme.sectionGap - 2
                width: parent.width - 16
                icon: Icons.devices
                text: menu.shown.length > 0 ? "Other devices" : "Devices"
                arrow: true
                turned: menu.choosing
                onChosen: menu.choosing = !menu.choosing
            }
        }
        Unfold {
            id: list
            transform: Translate { y: connected.offset + line.offset }
            open: menu.choosing
            contentHeight: Math.min(rows.implicitHeight, Theme.menuListHeight)

            Flickable {
                width: parent.width
                height: list.contentHeight
                contentHeight: rows.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                ColumnLayout {
                    id: rows
                    x: 8 + Theme.menuIndent
                    width: parent.width - x - 8
                    spacing: 0
                    Repeater {
                        model: ScriptModel { values: menu.others }
                        DeviceRow {
                            color: device?.paired ? Theme.text : Theme.dimmed
                            inUse: "Connected"
                        }
                    }
                    Label {
                        Layout.preferredHeight: Theme.menuRowHeight
                        text: "Looking for devices…"
                        color: Theme.disabled
                    }
                }
            }
        }
    }

    ContextMenu {
        id: contextMenu
        area: menu
        origin: Qt.point(0, Theme.barHeight)   // of the window of the menus
        symbol: Icons.bluetooth
        onChosen: command => {
            if (command === "Disconnect") menu.clicked?.disconnect();
            else menu.clicked?.forget();
        }
        onOpenChanged: if (!open) menu.clicked = null
    }
    MouseArea {   // while it is open, a press anywhere else only closes it
        anchors.fill: parent
        enabled: contextMenu.open
        hoverEnabled: enabled
        acceptedButtons: Qt.AllButtons
        onPressed: contextMenu.open = false
        onWheel: contextMenu.open = false
    }

    // Left click connects, right click has the rest.
    component DeviceRow: MenuRow {
        id: entry
        required property var modelData
        readonly property var device: modelData
        property string inUse: ""   // said of one connected that gives no battery

        text: device?.name ?? ""
        status: !device ? ""
            : device.pairing ? "Pairing…"
            : BluetoothLink.device === device || device.state === BluetoothDeviceState.Connecting ? "Connecting…"
            : device.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
            : BluetoothLink.failed === device ? "Failed"
            : !device.connected ? ""
            : device.batteryAvailable ? Math.round(device.battery * 100) + "%" : inUse
        active: menu.clicked !== null && menu.clicked === device
        tapSound: !!device && !device.connected
        onChosen: if (!device.connected) BluetoothLink.open(device)
        onRightClicked: (x, y) => menu.offer(device, entry, x, y)
    }
}
