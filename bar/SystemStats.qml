import QtQuick
import Quickshell
import qs.common

// RAM usage and CPU temperature. Both open the same menu.
Grid {   // one line, or one column on an upright bar
    columns: Place.upright ? 1 : 1000
    id: stats
    required property MenuHost menus
    readonly property color barInk: parent?.barInk ?? Theme.text

    Component { id: systemMenu; SystemMenu {} }
    Connections { target: Menus; function onSought(ask) { for (const item of stats.children.filter(item => [memory, cpu, gpu, temperature].includes(item))) stats.menus.offer(ask, "system", item, systemMenu); } }
    // CPU and graphics are read only while their piece is shown.
    LazyLoader { active: stats.visible; component: ModuleOptions.statsSubscription }

    component Load: BarItem {
        id: load
        required property int percent
        text: percent < 0 ? "" : percent + "%"
        color: dimmedInk
        active: stats.menus.openItem === load
        onLeftPressed: stats.menus.prepare(load, systemMenu)
        onLeftClicked: stats.menus.toggle(load, systemMenu)
    }

    BarItem {
        id: memory
        shown: ModuleOptions.statsShown.showMemory
        readonly property string part: Math.floor(100 * Sensors.usedGib / Math.max(1, Sensors.totalGib)) + "%"
        text: upright ? part : "􀫦  " + part
        lead: upright ? chip : null
        Component { id: chip; Label { text: "􀫦"; color: memory.color } }
        tooltip: Sensors.usedGib.toFixed(1) + " of " + Sensors.totalGib.toFixed(1) + " GiB"
        color: dimmedInk
        active: stats.menus.openItem === memory
        onLeftPressed: stats.menus.prepare(memory, systemMenu)
        onLeftClicked: stats.menus.toggle(memory, systemMenu)
    }
    Load {
        id: cpu
        icon: Icons.cpu
        shown: ModuleOptions.statsShown.showCpu && percent >= 0   // comes in whole, with its number
        percent: Sensors.cpuPercent
        tooltip: "CPU"
    }
    Load {
        id: gpu
        icon: Icons.gpu
        shown: ModuleOptions.statsShown.showGpu && percent >= 0
        percent: Sensors.gpuPercent
        tooltip: "GPU"
    }
    BarItem {
        id: temperature
        icon: Icons.temperature
        iconTrim: 5
        shown: ModuleOptions.statsShown.showTemperature
        text: Sensors.degrees + "°"
        color: Sensors.degrees >= 90 ? Theme.alert : dimmedInk
        active: stats.menus.openItem === temperature
        onLeftPressed: stats.menus.prepare(temperature, systemMenu)
        onLeftClicked: stats.menus.toggle(temperature, systemMenu)
    }
}
