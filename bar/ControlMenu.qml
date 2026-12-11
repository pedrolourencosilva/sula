import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import qs.common

// Four sections: switches, brightness and volume, notifications, locking and power.
Item {
    id: menu

    signal chosen()

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool hasWifi: Networking.devices.values.some(d => d.type === DeviceType.Wifi)

    property bool choosingPower: false
    property bool showingNotices: false

    implicitWidth: 320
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

        GridLayout {   // switches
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
                text: "Keep awake"
                icon: Icons.coffee
                on: Awake.on
                onChosen: Awake.on = !Awake.on
            }
            Tile {
                text: "Do not disturb"
                icon: Icons.doNotDisturb
                on: Notices.quiet
                onChosen: Notices.setQuiet(!Notices.quiet)
            }
        }

        BrightnessRow {
            Layout.topMargin: Theme.sectionGap + 4   // tiles fill their height, rows do not
            Layout.preferredHeight: Theme.menuRowHeight
        }
        VolumeRow {
            Layout.preferredHeight: Theme.menuRowHeight
            nodes: menu.sink ? [menu.sink] : []
            iconOn: Icons.volumeUp
            iconOff: Icons.volumeOff
        }

        MenuRow {
            Layout.topMargin: Theme.sectionGap - 2
            enabled: Notices.all.length > 0
            icon: Icons.bell
            text: "Notifications"
            color: enabled ? Theme.text : Theme.dimmed
            status: enabled ? Notices.all.length : "None"
            arrow: enabled
            turned: noticeList.open
            onChosen: menu.showingNotices = !menu.showingNotices
        }
        Unfold {
            id: noticeList
            readonly property real listHeight: Math.min(noticeRows.implicitHeight, Theme.menuListHeight)
            open: menu.showingNotices && Notices.all.length > 0
            contentHeight: listHeight + Theme.menuRowHeight
            onOpenChanged: if (!open) menu.showingNotices = false

            Flickable {
                width: parent.width
                height: noticeList.listHeight
                contentHeight: noticeRows.implicitHeight
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                NoticeList {
                    id: noticeRows
                    x: 8 + Theme.menuIndent
                    width: parent.width - x - 8
                    onChosen: menu.chosen()
                }
            }
            MenuRow {
                x: 8 + Theme.menuIndent
                y: noticeList.listHeight
                width: parent.width - x - 8
                text: "Clear all"
                color: Theme.dimmed
                onChosen: if (noticeList.open) Notices.clear()
            }
        }

        MenuRow {
            Layout.topMargin: Theme.sectionGap - 2
            transform: Translate { y: noticeList.offset }
            icon: Icons.lock
            text: "Lock"
            onChosen: menu.run("loginctl", "lock-session")   // hypridle decides what locks
        }
        MenuRow {
            transform: Translate { y: noticeList.offset }
            icon: Icons.sleep
            text: "Suspend"
            onChosen: menu.run("systemctl", "suspend")   // hypridle locks first
        }
        MenuRow {
            transform: Translate { y: noticeList.offset }
            icon: Icons.power
            text: "Power"
            arrow: true
            turned: menu.choosingPower
            onChosen: menu.choosingPower = !menu.choosingPower
        }
        Unfold {
            id: powerList
            transform: Translate { y: noticeList.offset }
            open: menu.choosingPower
            contentHeight: powerRows.implicitHeight

            ColumnLayout {
                id: powerRows
                x: 8 + Theme.menuIndent
                width: parent.width - x - 8
                spacing: 0
                Repeater {
                    model: [
                        { name: "Log out", command: ["uwsm", "stop"] },
                        { name: "Restart", command: ["systemctl", "reboot"] },
                        { name: "Shut down", command: ["systemctl", "poweroff"] }
                    ]
                    MenuRow {
                        required property var modelData
                        text: modelData.name
                        onChosen: if (powerList.open) menu.run(...modelData.command)
                    }
                }
            }
        }
    }
}
