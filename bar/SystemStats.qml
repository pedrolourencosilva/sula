import QtQuick
import qs.common

// RAM usage and CPU temperature. Both open the same menu.
Row {
    id: stats
    required property MenuHost menus

    Component { id: systemMenu; SystemMenu {} }

    BarItem {
        id: memory
        text: "􀫦  " + Math.floor(100 * Sensors.usedGib / Math.max(1, Sensors.totalGib)) + "%"
        tooltip: Sensors.usedGib.toFixed(1) + " of " + Sensors.totalGib.toFixed(1) + " GiB"
        color: Ink.of(this).dimmed
        active: stats.menus.openItem === memory
        onLeftClicked: stats.menus.toggle(memory, systemMenu)
    }
    BarItem {
        id: temperature
        icon: Icons.temperature
        iconTrim: 5
        visible: Sensors.degrees > 0
        text: Sensors.degrees + "°"
        color: Sensors.degrees >= 90 ? Ink.of(this).alert : Ink.of(this).dimmed
        active: stats.menus.openItem === temperature
        onLeftClicked: stats.menus.toggle(temperature, systemMenu)
    }
}
