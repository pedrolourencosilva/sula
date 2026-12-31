import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs.common
import qs.pieces
import qs.services

// The cable, the Wi-Fi network (opens the list of the others) and the VPNs.
Item {
    id: menu

    readonly property var devices: Networking.devices.values
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var current: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property var available: wifi?.networks.values.filter(n => !n.connected && n.name !== "") ?? []
    property var others: []   // the same networks, in the order shown

    property bool nested: false          // opened from the control centre: only the Wi-Fi, with its list open
    signal back()
    property bool choosing: false        // the list of networks is open
    property bool choosingVpn: false
    property var asking: null            // network whose password is being typed
    property var clicked: null           // network whose right-click menu is open
    // Both read by MenuHost.
    readonly property bool wantsKeyboard: asking !== null
    readonly property var popup: contextMenu
    property bool climbs: false   // set by it: there is no room below (ListHold)

    implicitWidth: Math.round(280 * Theme.grow)   // as the text
    implicitHeight: column.implicitHeight + 20

    Component.onCompleted: { arrange(); if (nested) choosing = Networking.wifiEnabled; else Vpn.refresh(); }
    // Looking for networks costs power, so only while the list shows.
    Component.onDestruction: if (wifi) wifi.scannerEnabled = false
    onChoosingChanged: {
        asking = null;
        if (wifi) wifi.scannerEnabled = choosing;
    }
    onAvailableChanged: arrange()
    Connections {
        target: Networking
        function onWifiEnabledChanged() { if (!Networking.wifiEnabled) menu.choosing = false; else if (menu.nested) menu.choosing = true; }
    }

    // Networks already in the list keep their place, so nothing moves under the pointer.
    function arrange() {
        const sorted = [...available].sort((a, b) => (b.known - a.known) || (b.signalStrength - a.signalStrength));
        others = hold.merge(others, sorted, n => wifi?.networks.values.includes(n) ?? false);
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

        PageHead {
            visible: menu.nested
            Layout.fillWidth: true
            text: "Wi-Fi"
            on: Networking.wifiEnabled
            onBack: menu.back()
            onFlipped: Networking.wifiEnabled = !Networking.wifiEnabled
        }
        RowLayout {   // cable
            visible: menu.wired !== null && !menu.nested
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
            visible: menu.wifi !== null && !menu.nested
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
                onFlipped: parent.press()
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
                arrow: !menu.nested
                inUse: menu.nested && menu.current ? true : null
                turned: menu.choosing
                more: menu.current?.known ?? false
                active: menu.clicked !== null && menu.clicked === menu.current
                clickable: !menu.nested || more
                onChosen: if (menu.nested) offer(); else menu.choosing = !menu.choosing
                onRightClicked: (x, y) => menu.offer(menu.current, currentRow, x, y)
            }
        }
        Unfold {
            id: wifiList
            transform: Translate { y: network.offset }
            open: menu.choosing
            contentHeight: hold.height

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
                ListHold {
                    id: hold
                    climbs: menu.climbs
                    busy: contextMenu.open
                    wanted: Math.min(rows.implicitHeight + (menu.others.length > 0 ? 0 : Theme.menuRowHeight), Theme.menuListHeight)
                    onSteadyChanged: if (!steady) menu.arrange()
                }

                ColumnLayout {
                    id: rows
                    x: 8 + Theme.menuIndent
                    width: parent.width - x - 8
                    spacing: 0
                    Unfold {   // of the one in use
                        open: menu.current !== null && !menu.nested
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
            visible: Vpn.list.length > 0 && !menu.nested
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
    ContextCatcher { menu: contextMenu }

    // A network to join. The line itself becomes the password field, so nothing moves.
    component NetworkRow: Item {
        id: entry
        required property var modelData
        readonly property string lost: modelData?.lost ?? ""   // its name, once it is gone (ListHold)
        readonly property var network: lost ? null : modelData
        enabled: !lost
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
        opacity: lost ? 1 : motion.shown
        transform: Translate { y: motion.offset }
        MenuSpring { id: turn; target: entry.typing ? 1 : 0 }   // 0 = name, 1 = password
        Spring { id: shake; target: 0; stiffness: Theme.shakeStiffness; damping: Theme.shakeDamping }

        MenuRow {
            id: nameRow
            anchors.fill: parent
            visible: opacity > 0.01
            enabled: !entry.typing
            opacity: Math.max(0, Math.min(1, 1 - turn.value))
            text: entry.lost || (entry.network?.name ?? "")
            color: entry.lost ? motion.fading : Theme.dimmed
            status: entry.network?.state === ConnectionState.Connecting ? "Connecting…" : entry.problem
            trail: entry.lost ? null : marks
            Component {
                id: marks
                NetworkMarks {
                    locked: entry.network !== null && !entry.network.known && !menu.isOpen(entry.network)
                    strength: entry.network?.signalStrength ?? 0
                    ink: nameRow.dimmedInk
                }
            }
            more: (entry.network?.known ?? false) && status === ""   // what it is doing stays in sight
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
                QuickSpring { id: lit; quick: true; target: eyeMouse.containsMouse ? 1 : 0 }
                PressSpring { id: push; held: eyeMouse.pressed; contentSize: Theme.smallIconSize; symbol: Icons.eye }
                Icon {
                    anchors.centerIn: parent
                    size: Theme.smallIconSize
                    opacity: push.shade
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
