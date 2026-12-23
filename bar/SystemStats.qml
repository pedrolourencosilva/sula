import QtQuick
import Quickshell
import qs.common

// RAM usage, CPU, GPU and temperature: the ones chosen, as one button.
BarGroup {
    id: stats
    menu: Component { SystemMenu {} }
    tooltip: {
        const lines = [];
        if (memory.shown) lines.push("Memory: " + Sensors.usedGib.toFixed(1) + " of " + Sensors.totalGib.toFixed(1) + " GiB");
        if (cpu.shown) lines.push("CPU");
        if (gpu.shown) lines.push("GPU");
        if (temperature.shown) lines.push("Temperature");
        return lines.join("\n");
    }
    Connections { target: Menus; function onSought(ask) { stats.menus.offer(ask, "system", stats, stats.menu); } }
    // CPU and graphics are read only while their piece is shown. Not `stats.visible`: alone, one shows only once it is read.
    LazyLoader { active: stats.parent?.visible ?? false; component: ModuleOptions.statsSubscription }

    component Load: BarItem {
        required property int percent
        text: percent < 0 ? "" : percent + "%"
        color: dimmedInk
    }

    BarItem {
        id: memory
        shown: ModuleOptions.statsShown.showMemory
        readonly property string part: Math.floor(100 * Sensors.usedGib / Math.max(1, Sensors.totalGib)) + "%"
        text: upright ? part : "􀫦  " + part
        lead: upright ? chip : null
        Component { id: chip; Label { text: "􀫦"; color: memory.color } }
        color: dimmedInk
    }
    Load {
        id: cpu
        icon: Icons.cpu
        shown: ModuleOptions.statsShown.showCpu && percent >= 0   // comes in whole, with its number
        percent: Sensors.cpuPercent
    }
    Load {
        id: gpu
        icon: Icons.gpu
        shown: ModuleOptions.statsShown.showGpu && percent >= 0
        percent: Sensors.gpuPercent
    }
    BarItem {
        id: temperature
        icon: Icons.temperature
        iconTrim: 5
        shown: ModuleOptions.statsShown.showTemperature
        text: Sensors.degrees + "°"
        color: Sensors.degrees >= 90 ? Theme.alert : dimmedInk
    }
}
