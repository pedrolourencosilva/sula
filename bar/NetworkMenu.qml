import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs.common

// The cable, the Wi-Fi network (opens the list of the others) and the VPNs.
Item {
    id: menu

    readonly property var devices: Networking.devices.values
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var current: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property var available: wifi?.networks.values.filter(n => !n.connected && n.name !== "") ?? []
    property var others: []   // the same networks, in the order shown

    property bool choosing: false        // the list of networks is open
    property bool choosingVpn: false
    property var asking: null            // network whose password is being typed
    property var clicked: null           // network whose right-click menu is open
    // Both read by MenuHost.
    readonly property bool wantsKeyboard: asking !== null
    readonly property var popup: contextMenu

    implicitWidth: 280
    implicitHeight: column.implicitHeight + 20

    Component.onCompleted: { arrange(); Vpn.refresh(); }
    // Looking for networks costs power, so only while the list shows.
    Component.onDestruction: if (wifi) wifi.scannerEnabled = false
    onChoosingChanged: {
        asking = null;
        if (wifi) wifi.scannerEnabled = choosing;
    }
    onAvailableChanged: arrange()
    Connections {
        target: Networking
        function onWifiEnabledChanged() { if (!Networking.wifiEnabled) menu.choosing = false; }
    }

    // Networks already in the list keep their place, so nothing moves under the pointer.
    function arrange() {
        const kept = others.filter(n => available.includes(n));
        const fresh = available.filter(n => !kept.includes(n));
        fresh.sort((a, b) => (b.known - a.known) || (b.signalStrength - a.signalStrength));
        others = kept.concat(fresh);
        if (asking && !others.includes(asking)) asking = null;
    }

    function offer(network, row, x, y) {
        if (!network?.known) return;
        const p = row.mapToItem(menu, x, y);
        contextMenu.next(() => {
            if (!network) return;   // gone meanwhile
            clicked = network;
            contextMenu.title = network.name;
            contextMenu.commands = network.connected ? ["Disconnect", "Forget this network"] : ["Forget this network"];
            contextMenu.show(p.x, p.y);
        });
    }

    function usesPassword(network) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security);
    }
    function isOpen(network) {
        return [WifiSecurityType.Open, WifiSecurityType.Owe].includes(network.security);
    }
    function speed(mbps) {
        return mbps >= 1000 ? mbps / 1000 + " Gb/s" : mbps > 0 ? mbps + " Mb/s" : "";
    }

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0

        RowLayout {   // cable
            visible: menu.wired !== null
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.menuRowHeight
            spacing: 10
            Icon {
                path: Icons.ethernet
                Layout.preferredWidth: width
                Layout.preferredHeight: height
            }
            Label { text: "Ethernet"; Layout.fillWidth: true }
            Label { text: menu.speed(menu.wired?.linkSpeed ?? 0); color: Theme.dimmed; Layout.rightMargin: 2 }
        }

        MenuRow {   // Wi-Fi
            visible: menu.wifi !== null
            icon: Networking.wifiEnabled ? Icons.wifi : Icons.offline
            text: "Wi-Fi"
            tapSound: false
            onChosen: {
                Cove.toggle(!Networking.wifiEnabled);
                Networking.wifiEnabled = !Networking.wifiEnabled;
            }
            Switch {
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                on: Networking.wifiEnabled
            }
        }
        Unfold {
            id: network
            open: menu.wifi !== null && Networking.wifiEnabled
            contentHeight: currentRow.y + Theme.menuRowHeight

            MenuRow {
                id: currentRow
                y: Theme.sectionGap - 2
                x: 8
                width: parent.width - 16
                icon: Icons.router
                text: menu.current?.name ?? "Not connected"
                color: menu.current ? Theme.text : Theme.dimmed
                arrow: true
                turned: menu.choosing
                active: menu.clicked !== null && menu.clicked === menu.current
                onChosen: menu.choosing = !menu.choosing
                onRightClicked: (x, y) => menu.offer(menu.current, currentRow, x, y)
            }
        }
        Unfold {
            id: wifiList
            transform: Translate { y: network.offset }
            open: menu.choosing
            contentHeight: Math.min(rows.implicitHeight + (menu.others.length > 0 ? 0 : Theme.menuRowHeight), Theme.menuListHeight)

            Label {
                visible: opacity > 0.01
                opacity: Math.max(0, Math.min(1, looking.value))
                Spring { id: looking; target: menu.others.length === 0 ? 1 : 0 }
                x: 8 + Theme.menuIndent
                y: rows.implicitHeight
                height: Theme.menuRowHeight
                text: "Looking for networks…"
                color: Theme.dimmed
            }
            Flickable {
                id: view
                width: parent.width
                height: wifiList.contentHeight
                contentHeight: rows.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                layer.enabled: edges.active
                layer.effect: edges.effect
                ScrollEdges { id: edges; viewport: view }

                ColumnLayout {
                    id: rows
                    x: 8 + Theme.menuIndent
                    width: parent.width - x - 8
                    spacing: 0
                    Unfold {   // of the one in use
                        open: menu.current !== null
                        contentHeight: Theme.menuRowHeight
                        MenuRow {
                            x: 8
                            width: parent.width - 16
                            text: "Disconnect"
                            onChosen: menu.current?.disconnect()
                        }
                    }
                    Repeater {
                        model: ScriptModel { values: menu.others }   // keeps the rows that stay
                        NetworkRow {}
                    }
                }
            }
        }

        ColumnLayout {   // VPN
            visible: Vpn.list.length > 0
            Layout.topMargin: Theme.sectionGap - 2
            spacing: 0
            transform: Translate { y: network.offset + wifiList.offset }

            MenuRow {
                icon: Icons.vpn
                text: "VPN"
                status: Vpn.current?.name ?? ""
                arrow: true
                turned: menu.choosingVpn
                onChosen: menu.choosingVpn = !menu.choosingVpn
            }
            Unfold {
                open: menu.choosingVpn
                contentHeight: vpnRows.implicitHeight

                ColumnLayout {
                    id: vpnRows
                    x: 8 + Theme.menuIndent
                    width: parent.width - x - 8
                    spacing: 0
                    Repeater {
                        model: Vpn.list
                        MenuRow {
                            required property var modelData
                            text: modelData.name
                            color: modelData.active ? Theme.text : Theme.dimmed
                            status: Vpn.busy === modelData.uuid ? (modelData.active ? "Disconnecting…" : "Connecting…")
                                : Vpn.failed === modelData.uuid ? "Could not connect"
                                : modelData.active ? "Connected" : ""
                            onChosen: Vpn.toggle(modelData)
                        }
                    }
                }
            }
        }
    }

    ContextMenu {
        id: contextMenu
        area: menu
        symbol: Icons.wifi
        onChosen: command => {
            if (command === "Disconnect") menu.clicked?.disconnect();
            else menu.clicked?.forget();
        }
        onOpenChanged: if (!open) menu.clicked = null
    }
    MouseArea {   // while it is open, a press anywhere else closes it; the right button goes on, to what has a menu there
        anchors.fill: parent
        enabled: contextMenu.open
        hoverEnabled: enabled
        acceptedButtons: Qt.AllButtons
        onPressed: e => { contextMenu.open = false; e.accepted = e.button !== Qt.RightButton; }
        onWheel: contextMenu.open = false
    }

    // A network to join. The line itself becomes the password field, so nothing moves.
    component NetworkRow: Item {
        id: entry
        required property var modelData
        readonly property var network: modelData
        readonly property bool typing: network !== null && menu.asking === network
        property string problem: ""
        // A password was sent: the field stays, with the wheel, until the network answers. Joined,
        // the network leaves this list and the line goes with it; refused, the field shakes.
        property bool joining: false
        property bool seen: false   // the password, with the eye: hidden again each time the field opens
        onTypingChanged: seen = false

        Layout.fillWidth: true
        implicitHeight: Theme.menuRowHeight

        function ask() {
            field.text = "";
            menu.asking = network;
        }
        function refuse() {
            Cove.play("refused");
            shake.velocity = -Theme.shakeSpeed;
            shake.start();
            glow.flash();
        }
        function join() {
            if (field.text === "") return;
            if (field.text.length < 8) { refuse(); return; }   // the shortest a Wi-Fi password can be: it stays, to go on
            problem = "";
            joining = true;
            seen = false;
            NewNetwork.trying(network);
            network.connectWithPsk(field.text);
            field.text = "";
        }

        Connections {
            target: entry.network
            function onStateChanged() {   // joined: the field closes back into the line
                if (entry.joining && entry.network.state === ConnectionState.Connected) {
                    Cove.play("accepted");
                    entry.joining = false;
                    menu.asking = null;
                }
            }
            function onConnectionFailed(reason) {
                const refused = NewNetwork.refused(reason);
                const waited = entry.joining;
                entry.joining = false;
                if (refused && menu.usesPassword(entry.network)) {
                    entry.problem = "";
                    if (menu.asking !== entry.network) entry.ask();
                    if (waited) entry.refuse();
                } else {
                    entry.problem = "Could not connect";
                    if (menu.asking === entry.network) menu.asking = null;
                }
            }
        }
        RowMotion { id: motion; row: entry; still: wifiList.open && Math.abs(wifiList.offset) < 0.5; fades: still }
        opacity: motion.shown
        transform: Translate { y: motion.offset }
        Spring { id: turn; target: entry.typing ? 1 : 0 }   // 0 = name, 1 = password
        Spring { id: shake; target: 0; stiffness: Theme.shakeStiffness; damping: Theme.shakeDamping }

        MenuRow {
            id: nameRow
            anchors.fill: parent
            visible: opacity > 0.01
            enabled: !entry.typing
            opacity: Math.max(0, Math.min(1, 1 - turn.value))
            text: entry.network?.name ?? ""
            color: Theme.dimmed
            status: entry.network?.state === ConnectionState.Connecting ? "Connecting…" : entry.problem
            trail: Component {
                Row {
                    spacing: 6
                    Icon {   // it will ask for a password
                        visible: entry.network !== null && !entry.network.known && !menu.isOpen(entry.network)
                        path: Icons.lock
                        size: Theme.smallIconSize
                        color: nameRow.dimmedInk
                    }
                    Icon {   // the whole symbol, faint, and what there is of it
                        readonly property real strength: entry.network?.signalStrength ?? 0
                        path: Icons.wifi
                        size: Theme.smallIconSize
                        color: Theme.disabled
                        Icon {
                            path: parent.strength >= 0.67 ? Icons.wifi : parent.strength >= 0.34 ? Icons.wifiFair : Icons.wifiWeak
                            size: Theme.smallIconSize
                            color: nameRow.dimmedInk
                        }
                    }
                }
            }
            active: menu.clicked !== null && menu.clicked === entry.network
            onChosen: {
                entry.problem = "";
                if (entry.network.known || menu.isOpen(entry.network)) {
                    menu.asking = null;
                    entry.network.connect();
                } else if (menu.usesPassword(entry.network)) entry.ask();
                else entry.problem = "Not supported";
            }
            onRightClicked: (x, y) => menu.offer(entry.network, nameRow, x, y)
        }

        Rectangle {
            anchors { fill: parent; leftMargin: -8; rightMargin: -8; topMargin: 1; bottomMargin: 1 }
            visible: opacity > 0.01
            opacity: Math.max(0, Math.min(1, turn.value))
            radius: 7
            color: Theme.highlight
            transform: Translate { x: shake.value }

            RefusedGlow { id: glow }

            PasswordInput {
                id: field
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 + Theme.smallIconSize + 6 }
                hidden: !entry.seen
                enabled: entry.typing
                readOnly: entry.joining
                focus: entry.typing
                onFocusChanged: if (focus) forceActiveFocus()
                property int written: 0   // its length at the last edit, to tell deleting from writing
                onTextEdited: { Cove.typed(text === "" || text.length < written); written = text.length; }
                onTextChanged: if (text === "") written = 0
                onAccepted: entry.join()
                Keys.onEscapePressed: { entry.joining = false; menu.asking = null; }
            }
            Label {
                visible: field.text === "" && !entry.joining
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                elide: Text.ElideRight
                color: Theme.dimmed
                text: "Password for " + (entry.network?.name ?? "")
            }
            Wheel {
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                turning: entry.joining
            }
            Item {   // the eye, in the wheel's place once there is something to see
                id: eye
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: Theme.smallIconSize + 16
                enabled: field.text !== "" && !entry.joining
                visible: there.value > 0.01
                opacity: Math.max(0, Math.min(1, there.value))
                Spring { id: there; target: eye.enabled ? 1 : 0 }
                Spring { id: lit; target: eyeMouse.containsMouse ? 1 : 0 }
                PressSpring { id: push; held: eyeMouse.pressed; contentSize: Theme.smallIconSize; symbol: Icons.eye }
                Icon {
                    anchors.centerIn: parent
                    size: Theme.smallIconSize
                    scale: push.factor * (0.6 + 0.4 * there.still(1))
                    path: entry.seen ? Icons.eyeOff : Icons.eye
                    color: Qt.alpha(Theme.text, Theme.dimmed.a + (Theme.text.a - Theme.dimmed.a) * Math.max(0, Math.min(1, lit.value)))
                }
                MouseArea {
                    id: eyeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: { Cove.tap(); entry.seen = !entry.seen; }
                }
            }
        }
    }
}
