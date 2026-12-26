import QtQuick
import Quickshell.Services.UPower
import qs.common
import qs.modules.menus
import qs.common.options
import qs.pieces
import qs.services

// The battery in the bar.
BarItem {
    id: cell
    required property MenuHost menus

Component { id: batteryMenu; BatteryMenu {} }

    readonly property var battery: UPower.displayDevice
    readonly property int charge: Math.round((battery?.percentage ?? 0) * 100)
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging
    visible: battery?.isPresent ?? false
    text: ModuleOptions.showBatteryPercentage ? charge + "%" : ""
    tooltip: [ModuleOptions.showBatteryPercentage ? "" : charge + "%", BatteryTime.text].filter(part => part).join("  ")
    color: charge <= 15 && !charging ? BarTone.alert(ink) : ink
    active: cell.menus.openItem === cell
    onLeftPressed: cell.menus.prepare(cell, batteryMenu)
    onLeftClicked: cell.menus.toggle(cell, batteryMenu)

    lead: Component { Battery { charge: cell.charge; charging: cell.charging; color: cell.color; height: cell.upright ? implicitHeight : Theme.barHeight } }
}
