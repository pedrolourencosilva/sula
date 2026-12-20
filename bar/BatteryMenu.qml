import QtQuick
import Quickshell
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
    readonly property real secondsLeft: charging ? battery.timeToFull : draining ? battery.timeToEmpty : 0

    readonly property var limits: [
        { percent: 60, note: "Longest life" },
        { percent: 80, note: "Everyday use" },
        { percent: 100, note: "Full charge" }
    ]

    property bool choosingLimit: false

    implicitWidth: 280
    implicitHeight: column.implicitHeight + 20

    function duration(seconds) {
        const minutes = Math.round(seconds / 60);
        const h = Math.floor(minutes / 60), m = minutes % 60;
        return h === 0 ? m + " min" : m === 0 ? h + " h" : h + " h " + m + " min";
    }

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
                text: (menu.secondsLeft > 0 ? menu.duration(menu.secondsLeft) + (menu.charging ? " to full  " : " left  ") : "")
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
                    model: menu.limits
                    MenuRow {
                        required property var modelData
                        text: modelData.percent + "%"
                        status: modelData.note
                        color: modelData.percent === ChargeLimit.percent ? Theme.text : Theme.dimmed
                        onChosen: {
                            ChargeLimit.set(modelData.percent);
                            menu.choosingLimit = false;
                        }
                    }
                }
            }
        }

        PowerMode {
            id: powerMode
            Layout.topMargin: Theme.sectionGap - 2
            Layout.fillWidth: true
            transform: Translate { y: limitList.offset }
        }

        MenuRow {
            Layout.topMargin: Theme.sectionGap - 2
            icon: Icons.tune
            transform: Translate { y: limitList.offset + powerMode.offset }
            text: "Power & lock settings"
            onChosen: Settings.showPage("power", "", menu.QsWindow.window?.screen?.name)
        }
    }
}
