import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// Three sections: switches, brightness and volume, locking and power.
Item {
    id: menu

    signal chosen()

    // The glass of the menu and where this is on the screen (MenuHost), for the tiles that are off
    property var pane: null
    property point origin
    readonly property rect sheet: Qt.rect(origin.x + column.x, origin.y + column.y, column.width, power.y + power.height)   // one light, from the first tile to the power bar

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool hasWifi: Networking.devices.values.some(d => d.type === DeviceType.Wifi)
    readonly property var network: Networking.devices.values.find(d => d.type === DeviceType.Wifi && d.connected)?.networks.values.find(n => n.connected) ?? null
    readonly property var paired: Bluetooth.devices.values.filter(d => d.connected)
    // An adapter may go away with airplane mode: its tile stays while the menu is open.
    property bool hasBluetooth: adapter !== null
    onAdapterChanged: if (adapter) hasBluetooth = true

    // What reads the screen starts once the menu has left it.
    property var later: null
    Component.onCompleted: Actions.look()
    Component.onDestruction: if (later) Actions.soon(later.run, later.id === "colour")

    property bool choosingPower: false
    property bool leaving: false   // asked whether to log out
    readonly property int ring: 3  // room under the last tiles for the mark of the arrows
    onChoosingPowerChanged: sure = ""
    onLeavingChanged: if (leaving) askedAt = Date.now()
    property bool asksToLeave: false   // which of the two is under the row, also while it closes
    function under(leave) { asksToLeave = leave; if (!below.visible) swap.snap(); }
    MenuSpring { id: swap; target: menu.asksToLeave ? 1 : 0 }

    // Logging out is only a symbol: it asks under the row, where Power unfolds, and one takes the place of the other. Restarting and shutting down ask in their own tile: a second click does it.
    // Leaving the line, or a few seconds, takes the question back. A double click is not an answer.
    property string sure: ""
    property real askedAt: 0
    onSureChanged: if (sure !== "") { askedAt = Date.now(); doubt.restart(); }
    Timer { id: doubt; interval: 4000; onTriggered: menu.sure = "" }
    function confirm(action) {
        if (sure !== action.name) sure = action.name;
        else if (Date.now() - askedAt > 400) run(...action.command);
    }

    // What this machine may do, from logind: "yes", or "challenge" when it asks for a password.
    property bool canSuspend: true
    property bool canHibernate: false

    Process {
        running: true   // the menu exists only while open, so this asks once per opening
        command: ["sh", "-c", "for m in CanSuspend CanHibernate; do busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager $m; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const allowed = text.trim().split("\n").map(l => /"(yes|challenge)"/.test(l));
                if (allowed.length !== 2) return;   // logind did not answer: keep the defaults
                menu.canSuspend = allowed[0];
                menu.canHibernate = allowed[1];
            }
        }
    }

    implicitWidth: Math.round(300 * Theme.grow)   // the names of the tiles fit with larger text
    implicitHeight: column.implicitHeight + 32 - (below.open ? ring : 0)

    function run(...command) {
        chosen();
        Quickshell.execDetached(command);
    }

    // Pipewire only sends the volume of tracked nodes.
    PwObjectTracker { objects: [menu.sink].filter(n => n) }

    ColumnLayout {
        id: column
        x: 16; y: 16
        width: parent.width - 32
        spacing: 0

        TileGrid {   // the connections, larger, and the rest around them
            id: tiles
            pane: menu.pane
            sheet: menu.sheet
            origin: Qt.point(menu.origin.x + column.x + x, menu.origin.y + column.y + y)
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
            // Wi-Fi is two by two and Bluetooth beside it; with only one of them it is a wide one, and with none there is no airplane mode
            readonly property int links: (menu.hasWifi ? 1 : 0) + (menu.hasBluetooth ? 1 : 0)
            columns: links === 0 ? 5 : 4
            rows: [1, 2, 3][links]
            function square(n) {   // the place of the small one number `n`
                const at = links === 2 ? [[2, 1], [3, 1], [0, 2], [1, 2], [2, 2], [3, 2]][n]
                    : links === 1 ? [[2, 0], [3, 0], [0, 1], [1, 1], [2, 1], [3, 1]][n] : [n - 1, 0];
                return Qt.rect(at[0], at[1], 1, 1);
            }

            Tile {
                text: "Wi-Fi"
                detail: !on ? "Off" : menu.network?.name || "Not connected"
                icon: on ? Icons.wifi : Icons.offline
                visible: menu.hasWifi
                cell: tiles.links === 2 ? Qt.rect(0, 0, 2, 2) : Qt.rect(0, 0, 2, 1)
                on: Networking.wifiEnabled
                onChosen: Networking.wifiEnabled = !Networking.wifiEnabled
            }
            Tile {
                text: "Bluetooth"
                detail: !on ? "Off" : menu.paired.length > 1 ? menu.paired.length + " devices" : menu.paired[0]?.name || "No devices"
                icon: on ? Icons.bluetooth : Icons.bluetoothOff
                visible: menu.hasBluetooth
                enabled: menu.adapter !== null
                cell: tiles.links === 2 ? Qt.rect(2, 0, 2, 1) : Qt.rect(0, 0, 2, 1)
                on: BluetoothLink.powered
                onChosen: BluetoothLink.power(!on)
            }
            Tile {
                text: "Airplane mode"
                icon: Icons.airplane
                visible: tiles.links > 0
                cell: tiles.square(0)
                on: Airplane.on
                onChosen: Airplane.set(!Airplane.on)
            }
            Tile {
                text: "Do not disturb"
                icon: Icons.bellOff
                cell: tiles.square(1)
                on: Notices.quiet
                onChosen: Notices.setQuiet(!Notices.quiet)
            }
            Tile {
                text: "Keep awake"
                icon: Icons.coffee
                cell: tiles.square(2)
                on: Awake.on
                onChosen: Awake.set(!Awake.on)
            }
            Tile {
                text: "Night light"
                icon: Icons.nightLight
                enabled: NightLight.available || !NightLight.ready   // not dimmed while it is asked
                cell: tiles.square(3)
                on: NightLight.warm
                onChosen: NightLight.toggle()
                Component.onCompleted: if (!NightLight.available) NightLight.refresh()
            }
            Repeater {
                model: ["screenshot", "colour"]
                Tile {
                    required property string modelData
                    required property int index
                    readonly property var does: Actions.list.find(a => a.id === modelData)
                    text: does.name
                    icon: does.icon
                    action: true
                    enabled: Actions.tools === null || does.can()
                    cell: tiles.square(4 + index)
                    onChosen: { menu.later = does; menu.chosen(); }
                }
            }
        }

        PowerMode {   // a section of its own; a laptop has it in the battery menu
            id: powerMode
            visible: available && !(UPower.displayDevice?.isPresent ?? false)
            Layout.topMargin: Theme.sectionGap + 4   // tiles fill their height, rows do not
            Layout.fillWidth: true
        }
        BrightnessRow {
            id: brightness
            readonly property real gap: powerMode.visible ? Theme.sectionGap - 2 : Theme.sectionGap + 4
            visible: DisplayBrightness.maximum > 0   // a desktop computer has none
            transform: Translate { y: powerMode.offset }
            Layout.topMargin: gap
            Layout.preferredHeight: Theme.menuRowHeight
        }
        VolumeRow {
            visible: menu.sink !== null && AudioDevices.present
            transform: Translate { y: powerMode.offset }
            Layout.topMargin: brightness.visible ? 0 : brightness.gap
            Layout.preferredHeight: Theme.menuRowHeight
            output: true
            nodes: menu.sink ? [menu.sink] : []
            iconOn: Icons.volumeUp
            iconOff: Icons.volumeOff
        }

        TileGrid {   // one bar: what is done once does not look like what stays on
            id: power
            gap: 0
            cellHeight: Theme.controlBarHeight
            readonly property int before: 1 + (menu.canSuspend ? 1 : 0) + (menu.canHibernate ? 1 : 0)   // the ones that come back
            columns: before + 2
            transform: Translate { y: powerMode.offset }
            Layout.topMargin: Theme.sectionGap - 2
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight

            readonly property bool glassy: !Theme.strong && menu.pane !== null && menu.pane.loaded > 0
            TileGlass {
                anchors.fill: parent
                visible: power.glassy
                pane: menu.pane
                sheet: menu.sheet
                place: Qt.point(menu.origin.x + column.x + power.x, menu.origin.y + column.y + power.y + powerMode.offset)
            }
            Rectangle {
                anchors.fill: parent
                visible: !power.glassy
                radius: Theme.controlTileRadius
                color: Theme.controlBar
                border { width: Theme.strong ? 1 : 0; color: Theme.outline }
            }
            Repeater {
                model: power.columns - 1
                Rectangle {
                    required property int index
                    x: power.place(Qt.rect(index + 1, 0, 1, 1)).x
                    y: Math.round((power.height - height) / 2)
                    width: 1
                    height: Theme.iconSize
                    color: Theme.outline
                }
            }
            Tile {
                text: "Lock"
                icon: Icons.lock
                action: true
                part: true
                cell: Qt.rect(0, 0, 1, 1)
                onChosen: menu.run("loginctl", "lock-session")   // hypridle decides what locks
            }
            Tile {
                text: "Sleep"
                icon: Icons.sleep
                action: true
                part: true
                visible: menu.canSuspend
                cell: Qt.rect(1, 0, 1, 1)
                onChosen: menu.run("systemctl", "suspend")   // hypridle locks first
            }
            Tile {
                text: "Hibernate"
                icon: Icons.hibernate
                action: true
                part: true
                visible: menu.canHibernate
                cell: Qt.rect(power.before - 1, 0, 1, 1)
                onChosen: menu.run("systemctl", "hibernate")   // hypridle locks first, as for suspend
            }
            Tile {
                text: "Log out"
                icon: Icons.logout
                action: true
                part: true
                turned: menu.leaving
                cell: Qt.rect(power.before, 0, 1, 1)
                onChosen: { menu.under(true); menu.leaving = !menu.leaving; menu.choosingPower = false; }
            }
            Tile {
                text: "Power"
                icon: Icons.power
                action: true
                part: true
                turned: menu.choosingPower
                cell: Qt.rect(power.before + 1, 0, 1, 1)
                onChosen: { menu.under(false); menu.choosingPower = !menu.choosingPower; menu.leaving = false; }
            }
        }
        Unfold {
            id: below
            transform: Translate { y: powerMode.offset }
            open: menu.choosingPower || menu.leaving
            contentHeight: ends.y + ends.implicitHeight + menu.ring

            TileGrid {
                id: ends
                x: 8; y: tiles.gap
                pane: menu.pane
                sheet: menu.sheet
                origin: Qt.point(menu.origin.x + column.x + below.x, menu.origin.y + column.y + below.y + powerMode.offset + y)   // Unfold has 8 more on each side
                width: parent.width - 16
                height: implicitHeight
                columns: 2
                cellHeight: Theme.tileHeight
                opacity: Math.max(0, Math.min(1, 1 - swap.value))
                visible: opacity > 0
                Repeater {
                    model: [
                        { name: "Restart", icon: Icons.restart, command: ["systemctl", "reboot"] },
                        { name: "Shut down", icon: Icons.power, command: ["systemctl", "poweroff"] }
                    ]
                    Tile {
                        required property var modelData
                        required property int index
                        text: modelData.name
                        icon: modelData.icon
                        line: true
                        action: true
                        question: modelData.name + " now"
                        asking: menu.sure === modelData.name
                        onPointedChanged: if (!pointed && asking) menu.sure = ""
                        cell: Qt.rect(index, 0, 1, 1)
                        onChosen: if (menu.choosingPower) menu.confirm(modelData)
                    }
                }
            }
            TileGrid {
                x: ends.x; y: ends.y
                pane: menu.pane
                sheet: menu.sheet
                origin: ends.origin
                width: ends.width
                height: implicitHeight
                columns: 2
                cellHeight: Theme.tileHeight
                opacity: Math.max(0, Math.min(1, swap.value))
                visible: opacity > 0
                Tile {
                    text: "Cancel"
                    line: true
                    action: true
                    cell: Qt.rect(0, 0, 1, 1)
                    onChosen: menu.leaving = false
                }
                Tile {
                    text: "Log out now"
                    line: true
                    action: true
                    silent: true
                    cell: Qt.rect(1, 0, 1, 1)
                    onChosen: if (menu.leaving && Date.now() - menu.askedAt > 400) menu.run(Quickshell.shellDir + "/scripts/logout")
                }
            }
        }
    }
}
