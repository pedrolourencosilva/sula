import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.common

// The switch, the devices connected, and a line that opens the list of the others. While a device pairs
// with a code, the menu gives way to it (BluetoothCode): its line rises to be the title, and goes back after.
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
    // Read by MenuHost.
    readonly property var popup: contextMenu
    readonly property bool wantsKeyboard: page.wantsKeyboard
    function closing() { page.closing(); }
    function reopened() { page.reopened(); }

    property bool coded: false
    Binding on coded { when: page.live; value: BluetoothLink.asking; restoreMode: Binding.RestoreNone }   // closing, it stays as it is
    readonly property bool turned: turn.value > 0.001
    property real rowY: 10   // where the line of the device is, for its name to leave from there
    onCodedChanged: { contextMenu.open = false; findRow(); }
    function findRow() {
        rowY = 10;
        for (const row of [...rows.children, ...tops.children]) {
            if (!row.device || row.device !== BluetoothLink.asker) continue;
            const seen = row.mapToItem(column, 0, 0).y + column.y;
            rowY = Math.max(10, Math.min(column.implicitHeight + 10 - Theme.menuRowHeight, seen));
        }
    }
    Spring { id: turn; target: menu.coded ? 1 : 0 }

    implicitWidth: 280
    implicitHeight: coded ? page.implicitHeight : column.implicitHeight + 20

    Component.onCompleted: arrange()
    Component.onDestruction: BluetoothLink.wanted = false
    onSeenChanged: arrange()
    Connections { target: BluetoothLink; function onReadyChanged() { menu.arrange(); } }
    onChoosingChanged: {
        if (choosing) others = [];
        arrange();
        BluetoothLink.wanted = choosing;
    }
    onOnChanged: {
        if (!on) choosing = false;
        else { shown = []; arrange(); }
    }

    // Phones, computers and keyboards pair with a code: only with the pairing agent (docs/bluetooth.md).
    function canPair(device) {
        return device.deviceName !== "" && !device.blocked && (BluetoothLink.ready || !/^(phone|computer|input-keyboard)/.test(device.icon));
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
        visible: opacity > 0
        enabled: !menu.coded
        opacity: Math.max(0, Math.min(1, 1 - 2 * turn.value))
        transform: Translate { y: (10 - menu.rowY) * turn.value }   // with the line that rises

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
                id: tops
                x: 8; y: Theme.sectionGap - 2
                width: parent.width - 16
                spacing: 0
                Repeater {
                    model: ScriptModel { values: menu.shown }
                    DeviceRow {
                        icon: BluetoothLink.iconOf(device)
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
                    Label {
                        visible: menu.adapter?.discoverable ?? false
                        Layout.preferredHeight: Theme.menuRowHeight
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Visible as “" + (menu.adapter?.name ?? "") + "”"
                        color: Theme.disabled
                    }
                }
            }
        }
    }

    BluetoothCode {
        id: page
        width: parent.width
        turn: turn.value
        startY: menu.rowY
        startInk: BluetoothLink.asker?.paired ? Theme.text.a : Theme.dimmed.a   // as its line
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

        // While it is the title of the code, the name is there and not here.
        text: menu.turned && device === BluetoothLink.asker ? "" : device?.name ?? ""
        status: !device ? ""
            : device.pairing || BluetoothLink.device === device && !device.paired ? "Pairing…"
            : BluetoothLink.device === device || device.state === BluetoothDeviceState.Connecting ? "Connecting…"
            : device.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
            : BluetoothLink.failed === device ? BluetoothLink.problem
            : !device.connected ? ""
            : /^phone/.test(device.icon) ? "Connected"   // its battery comes in steps of about 20 %: 100 for a phone that is not full
            : device.batteryAvailable ? Math.round(device.battery * 100) + "%" : inUse
        active: menu.clicked !== null && menu.clicked === device
        tapSound: !!device && !device.connected
        onChosen: if (!device.connected) BluetoothLink.open(device)
        onRightClicked: (x, y) => menu.offer(device, entry, x, y)
    }
}
