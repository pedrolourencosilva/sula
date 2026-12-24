import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.UPower
import qs.common

// The power mode line and the list it unfolds, for the battery menu and, where there is no
// battery, the control centre. Hidden without a power-profiles service (power-profiles-daemon,
// tuned-ppd, tlp-pd); Performance only where the service offers it.
ColumnLayout {
    id: mode
    spacing: 0
    visible: available

    property bool available: false
    property bool choosing: false
    property var others: []   // the line says which is in use, and the list only what to change to (Pedro, 2026-12-24)
    Binding on others {   // as it folds it stays as it was
        when: mode.choosing
        value: mode.modes.filter(m => m.profile !== PowerProfiles.profile)
        restoreMode: Binding.RestoreNone
    }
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
                model: mode.others
                MenuRow {
                    required property var modelData
                    text: modelData.name
                    color: Theme.dimmed
                    onChosen: {
                        mode.choosing = false;   // first, or the list would change as it folds
                        PowerProfiles.profile = modelData.profile;
                    }
                }
            }
        }
    }
}
