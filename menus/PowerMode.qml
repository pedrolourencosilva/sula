import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.UPower
import qs.common
import qs.pieces

// The power mode line and the list it unfolds, for the battery menu and, where there is no
// battery, the control centre. Hidden without a power-profiles service (power-profiles-daemon,
// tuned-ppd, tlp-pd); Performance only where the service offers it.
ColumnLayout {
    id: mode
    spacing: 0
    visible: available

    property bool available: false
    property bool choosing: false
    readonly property real offset: list.offset   // for what is below to follow

    readonly property var modes: [
        { profile: PowerProfile.PowerSaver, name: "Power saver" },
        { profile: PowerProfile.Balanced, name: "Balanced" },
        { profile: PowerProfile.Performance, name: "Performance" }
    ].filter(m => m.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)

    Process {
        running: true   // the menus exist only while open, so this asks once per opening
        command: ["busctl", "--system", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus",
                  "org.freedesktop.DBus", "NameHasOwner", "s", "net.hadess.PowerProfiles"]
        stdout: StdioCollector { onStreamFinished: mode.available = text.trim() === "b true" }
    }

    MenuRow {
        icon: Icons.speed
        text: "Power mode"
        status: mode.modes.find(m => m.profile === PowerProfiles.profile)?.name ?? ""
        arrow: true
        turned: mode.choosing
        onChosen: mode.choosing = !mode.choosing
    }
    Unfold {
        id: list
        open: mode.choosing
        contentHeight: rows.implicitHeight

        ColumnLayout {
            id: rows
            x: 8 + Theme.menuIndent
            width: parent.width - x - 8
            spacing: 0
            Repeater {
                model: mode.modes
                MenuRow {
                    required property var modelData
                    text: modelData.name
                    readonly property bool current: modelData.profile === PowerProfiles.profile   // all are there, the one in use stronger (Pedro, 2026-12-24)
                    color: current ? Theme.text : Theme.dimmed
                    weight: current ? Theme.strongWeight : Theme.normalWeight
                    onChosen: {
                        PowerProfiles.profile = modelData.profile;
                        mode.choosing = false;
                    }
                }
            }
        }
    }
}
