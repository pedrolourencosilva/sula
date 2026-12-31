import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.common
import qs.pieces
import qs.services

// The switch, the devices connected, and a line that opens the list of the others. While a device pairs
// with a code, the menu gives way to it (BluetoothCode): its line rises to be the title, and goes back after.
Item {
    id: menu

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: BluetoothLink.powered
    // All that the two lists depend on, so that they are arranged again when it changes.
    readonly property var seen: Bluetooth.devices.values.map(d => [d.connected, d.paired, d.blocked, d.deviceName, d.icon])
    property var shown: []    // devices with a line of their own
    property var others: []   // devices in the list

    property bool nested: false          // in the control centre: its first line has the way back, and the list is open
    signal back()
    property bool choosing: false   // the list is open
    property var clicked: null      // device whose right-click menu is open
    // Read by MenuHost.
    readonly property var popup: contextMenu
    property bool climbs: false   // set by it: there is no room below (ListHold)
    readonly property bool wantsKeyboard: page.wantsKeyboard
    function closing() { page.closing(); }
    function reopened() { page.reopened(); }

    property bool coded: false
    Binding on coded { when: page.live; value: BluetoothLink.asking; restoreMode: Binding.RestoreNone }   // closing, it stays as it is
    readonly property bool turned: turn.value > 0.001
    property real rowY: 10   // where the line of the device is, for its name to leave from there
    onCodedChanged: { contextMenu.open = false; findRow(); }
    function findRow() {
        const found = Math.max(placeOf(BluetoothLink.asker, rows), placeOf(BluetoothLink.asker, tops));
        rowY = found < 0 ? 10 : found;
    }
    // Where the line of a device is, in the menu; -1: it has none there.
    function placeOf(device, list) {
        const row = device ? [...list.children].find(r => r.device === device) : null;
        if (!row) return -1;
        return Math.max(10, Math.min(column.implicitHeight + 10 - Theme.menuRowHeight, row.mapToItem(column, 0, 0).y + column.y));
    }
    property var flown: null   // the device whose name is on its way up
    MenuSpring { id: flight; moves: true; onRunningChanged: if (!running) menu.flown = null }
    onTurnedChanged: if (!turned) arrange()
    MenuSpring { id: turn; target: menu.coded ? 1 : 0 }

    property alias apart: sections.apart
    // With a code to compare, all of it is one
    readonly property var plates: sections.blend(sections.plates, sections.apart > 0.5 ? [Qt.rect(0, 0, width, page.implicitHeight)] : [], Math.max(0, Math.min(1, turn.value)))
    Sections {
        id: sections
        width: menu.width
        ends: {
            const first = Theme.menuRowHeight, mine = first + connected.shown;
            return [first, mine, mine + line.shown + list.shown];
        }
    }

    implicitWidth: Math.round(280 * Theme.grow)   // as the text
    implicitHeight: coded ? page.implicitHeight : column.implicitHeight + 20

    Component.onCompleted: { arrange(); if (nested) choosing = on; }
    Component.onDestruction: BluetoothLink.wanted = false
    onSeenChanged: arrange()
    Connections {
        target: BluetoothLink
        function onReadyChanged() { menu.arrange(); }
        function onDeviceChanged() { menu.arrange(); }
        function onPhaseChanged() { menu.arrange(); }
    }
    onChoosingChanged: {
        if (choosing) others = [];
        arrange();
        BluetoothLink.wanted = choosing;
    }
    onOnChanged: {
        if (!on) choosing = false;
        else { shown = []; arrange(); if (nested) choosing = true; }
    }

    // Phones, computers and keyboards pair with a code: only with the pairing agent (docs/bluetooth.md).
    function canPair(device) {
        return device.deviceName !== "" && !device.blocked && (BluetoothLink.ready || !/^(phone|computer|input-keyboard)/.test(device.icon));
    }

    // Still being paired or connected: BlueZ says connected long before it is done.
    function busy(device) {
        return BluetoothLink.device === device
            || BluetoothLink.asker === device && (BluetoothLink.phase === "ask" || BluetoothLink.phase === "wait");
    }
    // Devices keep their place while they can be seen. One that connects goes up to the connected ones: its name flies
    // there, and the other lines close up with the spring. With the pointer on the list it says "Connected" where it is,
    // and goes once the pointer leaves: another click would fall on the next device.
    function arrange() {
        if (turned && !coded) return;   // the name is on its way back to its line: once it is there
        const all = Bluetooth.devices.values;
        const byName = (a, b) => (b.paired - a.paired) || a.name.localeCompare(b.name);
        const top = shown.filter(d => all.includes(d) && (d.paired || d.connected));
        const fresh = hold.steady && !turned ? [] : all.filter(d => d.connected && !top.includes(d) && !busy(d));
        const flying = turned || !choosing ? null : fresh.find(d => others.includes(d)) ?? null;
        const from = flying ? placeOf(flying, rows) : -1;
        shown = top.concat(fresh.sort(byName));
        if (from >= 0) {
            flight.stop();
            flight.velocity = 0;
            flight.value = from;
            // Under the first line, and not connected.y: with none connected yet, the layout has not placed it.
            flight.target = column.y + power.y + power.height + tops.y + shown.indexOf(flying) * Theme.menuRowHeight;
            flown = flying;
        }

        const rest = all.filter(d => !shown.includes(d) && (d.paired || (choosing ? canPair(d) : others.includes(d))));
        others = hold.merge(others, rest.sort(byName), d => all.includes(d));
    }

    function offer(device, row, x, y) {
        const commands = [];
        if (device?.connected) commands.push("Disconnect");
        if (device?.paired) commands.push("Forget this device");
        if (commands.length === 0) return;
        const p = row.mapToItem(menu, x, y);
        contextMenu.next(() => {
            if (!device) return;   // gone meanwhile
            contextMenu.commands = commands;
            clicked = device;
            contextMenu.title = device.name;
            contextMenu.show(p.x, p.y);
        });
    }

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0
        visible: opacity > 0
        enabled: !menu.coded
        opacity: Math.max(0, Math.min(1, 1 - 2 * turn.value))
        transform: Translate { y: (10 - menu.rowY) * turn.still(0) }   // with the line that rises

        MenuRow {
            id: power
            icon: menu.nested ? "" : menu.on ? Icons.bluetooth : Icons.bluetoothOff
            lead: menu.nested ? backing : null
            starts: menu.nested ? Theme.iconSize + 12 : 0   // 4 after it
            Component { id: backing; BackButton { onBack: menu.back() } }
            text: "Bluetooth"
            tapSound: false
            onChosen: if (menu.adapter) {
                Cove.toggle(!menu.on);
                BluetoothLink.power(!menu.on);
            }
            Switch {
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                on: menu.on
                onFlipped: parent.press()
            }
        }
        Unfold {   // connected
            id: connected
            open: menu.on && menu.shown.length > 0
            contentHeight: sections.gap + menu.shown.length * Theme.menuRowHeight

            ColumnLayout {
                id: tops
                x: 8; y: sections.gap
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
            contentHeight: sections.gap + Theme.menuRowHeight

            MenuRow {
                x: 8; y: sections.gap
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
            contentHeight: hold.height

            Flickable {
                id: view
                width: parent.width
                height: list.contentHeight
                contentHeight: rows.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                layer.enabled: edges.active
                layer.effect: edges.effect
                ScrollEdges { id: edges; viewport: view }
                ListHold { id: hold; climbs: menu.climbs; busy: contextMenu.open; wanted: Math.min(rows.implicitHeight, Theme.menuListHeight); onSteadyChanged: if (!steady) menu.arrange() }

                ColumnLayout {
                    id: rows
                    x: 8 + Theme.menuIndent
                    width: parent.width - x - 8
                    spacing: 0
                    Repeater {
                        model: ScriptModel { values: menu.others }
                        DeviceRow {
                            color: lost ? leaving : device?.paired ? Theme.text : Theme.dimmed
                            inUse: "Connected"
                            fades: list.open && Math.abs(list.offset) < 0.5
                        }
                    }
                    Label {
                        Layout.preferredHeight: Theme.menuRowHeight
                        text: "Looking for devices…"
                        color: Theme.dimmed
                    }
                    Label {
                        visible: menu.adapter?.discoverable ?? false
                        Layout.preferredHeight: Theme.menuRowHeight
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Visible as “" + (menu.adapter?.name ?? "") + "”"
                        color: Theme.dimmed
                    }
                }
            }
        }
    }

    Label {   // the name of the one that just connected, going up
        visible: menu.flown !== null
        x: column.x + Theme.menuIndent
        y: flight.value
        width: parent.width - x - column.x
        height: Theme.menuRowHeight
        elide: Text.ElideRight
        opacity: column.opacity
        text: menu.flown?.name ?? ""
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
        symbol: Icons.bluetooth
        onChosen: command => {
            if (command === "Disconnect") menu.clicked?.disconnect();
            else menu.clicked?.forget();
        }
        onOpenChanged: if (!open) menu.clicked = null
    }
    ContextCatcher { menu: contextMenu }

    // Left click connects or disconnects, right click or "more" has the rest.
    component DeviceRow: MenuRow {
        id: entry
        required property var modelData
        readonly property string lost: modelData?.lost ?? ""   // its name, once it is gone (ListHold)
        readonly property var device: lost ? null : modelData
        enabled: !lost
        property string inUse: ""   // said of one that connected and waits to go up, in the place of its battery and of "more"

        // While it is the title of the code, the name is there and not here.
        text: menu.turned && device === BluetoothLink.asker || device && device === menu.flown ? "" : lost || (device?.name ?? "")

        // One that comes while the list is open fades in, and one that leaves or comes above moves this one with the spring.
        property bool fades: false
        RowMotion { id: motion; row: entry; fades: entry.fades }
        readonly property color leaving: motion.fading
        opacity: lost ? 1 : motion.shown
        transform: Translate { y: motion.offset }
        status: !device ? ""
            : device.pairing || BluetoothLink.device === device && !device.paired ? "Pairing…"
            : BluetoothLink.device === device || device.state === BluetoothDeviceState.Connecting ? "Connecting…"
            : device.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
            : BluetoothLink.failed === device ? BluetoothLink.problem
            : !device.connected ? ""
            : inUse !== "" ? inUse
            : /^phone/.test(device.icon) ? "Connected"   // its battery comes in steps of about 20 %: 100 for a phone that is not full
            : device.batteryAvailable ? Math.round(device.battery * 100) + "%" : ""
        more: !!device && (device.paired || device.connected) && !menu.busy(device) && BluetoothLink.failed !== device && !(device.connected && inUse !== "")   // what it is doing stays in sight
            && (device.state === BluetoothDeviceState.Connected || device.state === BluetoothDeviceState.Disconnected)
        active: menu.clicked !== null && menu.clicked === device
        onChosen: {
            if (!device.connected) BluetoothLink.open(device);
            else if (device.state === BluetoothDeviceState.Connected && !menu.busy(device)) device.disconnect();
        }
        onRightClicked: (x, y) => menu.offer(device, entry, x, y)
    }
}
