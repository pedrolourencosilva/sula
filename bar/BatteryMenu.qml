import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.common

// Two sections: battery and charge limit, power mode (where there is a power-profiles service).
Item {
    id: menu

    readonly property var battery: UPower.displayDevice
    readonly property bool charging: battery.state === UPowerDeviceState.Charging
    readonly property bool draining: battery.state === UPowerDeviceState.Discharging
    readonly property string stateName: charging ? "Charging"
        : UPower.onBattery ? "On battery"
        : draining ? "Plugged in, draining"   // the charger cannot keep up
        : "Plugged in"

    readonly property var limits: [
        { percent: 60, note: "Longest life" },
        { percent: 80, note: "Everyday use" },
        { percent: 100, note: "Full charge" }
    ]

    property bool choosingLimit: false
    property var others: []   // the line says which is in use, and the list only what to change to (Pedro, 2026-12-24)
    Binding on others {   // as it folds it stays as it was
        when: menu.choosingLimit
        value: menu.limits.filter(limit => limit.percent !== ChargeLimit.percent)
        restoreMode: Binding.RestoreNone
    }

    implicitWidth: 280
    implicitHeight: column.implicitHeight + 20

    Component.onCompleted: ChargeLimit.refresh()

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0

        RowLayout {   // battery
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.menuRowHeight
            spacing: 10
            Icon {
                path: menu.charging ? Icons.bolt : UPower.onBattery ? Icons.battery : Icons.plug
                Layout.preferredWidth: width
                Layout.preferredHeight: height
            }
            Label { text: menu.stateName; Layout.fillWidth: true }
            Label {
                color: Theme.dimmed
                Layout.rightMargin: 2
                text: (BatteryTime.text !== "" ? BatteryTime.text + "  " : "")
                    + Math.round(menu.battery.percentage * 100) + "%"
            }
        }

        MenuRow {
            visible: ChargeLimit.percent > 0
            icon: Icons.batteryLimit
            text: "Charge limit"
            status: ChargeLimit.percent + "%"
            arrow: true
            turned: menu.choosingLimit
            onChosen: menu.choosingLimit = !menu.choosingLimit
        }
        Unfold {
            id: limitList
            open: menu.choosingLimit
            contentHeight: limitRows.implicitHeight

            ColumnLayout {
                id: limitRows
                x: 8 + Theme.menuIndent
                width: parent.width - x - 8
                spacing: 0
                Repeater {
                    model: menu.others
                    MenuRow {
                        required property var modelData
                        text: modelData.percent + "%"
                        status: modelData.note
                        color: Theme.dimmed
                        onChosen: {
                            menu.choosingLimit = false;   // first, or the list would change as it folds
                            ChargeLimit.set(modelData.percent);
                        }
                    }
                }
            }
        }

        PowerMode {
            Layout.topMargin: Theme.sectionGap - 2
            Layout.fillWidth: true
            transform: Translate { y: limitList.offset }
        }
    }
}
