import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.common
import qs.pieces
import qs.services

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

    property alias apart: sections.apart
    readonly property var plates: sections.plates
    Sections {
        id: sections
        width: menu.width
        ends: {
            const first = Theme.menuRowHeight + (limit.visible ? Theme.menuRowHeight : 0) + limitList.shown;
            return [first, first + (mode.visible ? gap + mode.height + mode.offset : 0)];
        }
    }

    implicitWidth: Math.round(280 * Theme.grow)   // as the text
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
            id: limit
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
                    model: menu.limits
                    MenuRow {
                        required property var modelData
                        text: modelData.percent + "%"
                        status: modelData.note
                        inUse: modelData.percent === ChargeLimit.percent
                        closes: true
                        onChosen: {
                            ChargeLimit.set(modelData.percent);
                            menu.choosingLimit = false;
                        }
                    }
                }
            }
        }

        PowerMode {
            id: mode
            Layout.topMargin: sections.gap
            Layout.fillWidth: true
            transform: Translate { y: limitList.offset }
        }
    }
}
