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
    // At 0, 25, 50, 75 and 100%. While charging it is drawn instead.
    readonly property var icons: ["􀛪", "􀛩", "􀺶", "􀺸", "􀛨"]

    readonly property string glyph: charging ? "" : icons[Math.round(charge / 25)]
    visible: battery?.isPresent ?? false
    text: ModuleOptions.showBatteryPercentage ? charge + "%" : ""
    tooltip: [ModuleOptions.showBatteryPercentage ? "" : charge + "%", BatteryTime.text].filter(part => part).join("  ")
    color: charge <= 15 && !charging ? BarTone.alert(ink) : ink
    active: cell.menus.openItem === cell
    onLeftPressed: cell.menus.prepare(cell, batteryMenu)
    onLeftClicked: cell.menus.toggle(cell, batteryMenu)

    // The drawing stays put while the number comes and goes.
    lead: charging ? chargingIcon : glyphIcon
    TextMetrics { id: gap; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; text: "  " }
    Component {
        id: glyphIcon
        Label {
            height: cell.upright ? implicitHeight : Theme.barHeight
            text: cell.glyph
            color: cell.color
            rightPadding: cell.text !== "" && !cell.upright ? gap.advanceWidth - 5 : 0   // two spaces from the number
        }
    }
    Component {
        id: chargingIcon
        ChargingBattery { charge: cell.charge; color: cell.color; height: cell.upright ? Theme.iconSize : Theme.barHeight }
    }
}
