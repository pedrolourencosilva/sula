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
    Component.onDestruction: if (later) Actions.soon(later)

    property bool choosingPower: false
    onChoosingPowerChanged: sure = ""

    // Logging out, restarting and shutting down ask first, in their own line: a second click does it.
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

    implicitWidth: Math.round(320 * Theme.grow)   // the names of the tiles fit with larger text
    implicitHeight: column.implicitHeight + 26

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
                detail: !on ? "Off" : menu.paired.length > 1 ? menu.paired.length + " devices" : menu.paired[0]?.name || "Not connected"
                icon: on ? Icons.bluetooth : Icons.bluetoothOff
                visible: menu.hasBluetooth
                enabled: menu.adapter !== null
                cell: tiles.links === 2 ? Qt.rect(2, 0, 2, 1) : Qt.rect(0, 0, 2, 1)
                on: menu.adapter?.enabled ?? false
                onChosen: menu.adapter.enabled = !menu.adapter.enabled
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
                    onChosen: { menu.later = does.run; menu.chosen(); }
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

        MenuRow {
            transform: Translate { y: powerMode.offset }
            Layout.topMargin: Theme.sectionGap - 2
            icon: Icons.lock
            text: "Lock"
            onChosen: menu.run("loginctl", "lock-session")   // hypridle decides what locks
        }
        MenuRow {
            transform: Translate { y: powerMode.offset }
            icon: Icons.sleep
            text: "Sleep"
            visible: menu.canSuspend
            onChosen: menu.run("systemctl", "suspend")   // hypridle locks first
        }
        MenuRow {
            transform: Translate { y: powerMode.offset }
            icon: Icons.hibernate
            text: "Hibernate"
            visible: menu.canHibernate
            onChosen: menu.run("systemctl", "hibernate")   // hypridle locks first, as for suspend
        }
        MenuRow {
            transform: Translate { y: powerMode.offset }
            icon: Icons.power
            text: "Power"
            arrow: true
            turned: menu.choosingPower
            onChosen: menu.choosingPower = !menu.choosingPower
        }
        Unfold {
            id: powerList
            transform: Translate { y: powerMode.offset }
            open: menu.choosingPower
            contentHeight: powerRows.implicitHeight

            ColumnLayout {
                id: powerRows
                x: 8 + Theme.menuIndent
                width: parent.width - x - 8
                spacing: 0
                Repeater {
                    model: [
                        { name: "Log out", command: [Quickshell.shellDir + "/scripts/logout"], logout: true },
                        { name: "Restart", command: ["systemctl", "reboot"] },
                        { name: "Shut down", command: ["systemctl", "poweroff"] }
                    ]
                    MenuRow {
                        required property var modelData
                        text: modelData.name
                        question: modelData.name + " now"
                        asking: menu.sure === modelData.name
                        onPointedChanged: if (!pointed && asking) menu.sure = ""
                        tapSound: !(modelData.logout && asking)
                        onChosen: if (powerList.open) menu.confirm(modelData)
                    }
                }
            }
        }
    }
}
