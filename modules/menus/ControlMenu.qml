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

        GridLayout {   // switches, in pairs: connections, being left alone, the screen
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8
            columnSpacing: 8

            Tile {
                text: "Wi-Fi"
                icon: on ? Icons.wifi : Icons.offline
                enabled: menu.hasWifi
                on: Networking.wifiEnabled
                onChosen: Networking.wifiEnabled = !Networking.wifiEnabled
            }
            Tile {
                text: "Bluetooth"
                icon: on ? Icons.bluetooth : Icons.bluetoothOff
                enabled: menu.adapter !== null
                on: menu.adapter?.enabled ?? false
                onChosen: menu.adapter.enabled = !menu.adapter.enabled
            }
            Tile {
                text: "Airplane mode"
                icon: Icons.airplane
                enabled: menu.hasWifi || menu.adapter !== null
                on: Airplane.on
                onChosen: Airplane.set(!Airplane.on)
            }
            Tile {
                text: "Do not disturb"
                icon: Icons.bellOff
                on: Notices.quiet
                onChosen: Notices.setQuiet(!Notices.quiet)
            }
            Tile {
                text: "Keep awake"
                icon: Icons.coffee
                on: Awake.on
                onChosen: Awake.set(!Awake.on)
            }
            Tile {
                text: "Night light"
                icon: Icons.nightLight
                enabled: NightLight.available || !NightLight.ready   // not dimmed while it is asked
                on: NightLight.warm
                onChosen: NightLight.toggle()
                Component.onCompleted: if (!NightLight.available) NightLight.refresh()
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
