import QtQuick
import Quickshell.Services.UPower
import qs.common

// The battery in the bar.
BarItem {
    id: item
    required property MenuHost menus

Component { id: batteryMenu; BatteryMenu {} }

    readonly property var battery: UPower.displayDevice
    readonly property int charge: Math.round((battery?.percentage ?? 0) * 100)
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging
    // At 0, 25, 50, 75 and 100%. While charging it is drawn instead.
    readonly property var icons: ["􀛪", "􀛩", "􀺶", "􀺸", "􀛨"]

    readonly property string glyph: charging ? "" : icons[Math.round(charge / 25)]
    visible: battery?.isPresent ?? false
    text: !ModuleOptions.showBatteryPercentage ? glyph : (glyph ? glyph + "  " : "") + charge + "%"
    color: charge <= 15 && !charging ? Theme.alert : Theme.text
    active: item.menus.openItem === item
    onLeftClicked: item.menus.toggle(item, batteryMenu)

    lead: charging ? chargingIcon : null
    Component {
        id: chargingIcon
        ChargingBattery { charge: item.charge; color: item.color; height: Theme.barHeight }
    }
}
