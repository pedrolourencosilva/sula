import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// RAM usage and CPU temperature, read every 5 seconds.
Row {
    id: stats

    property real totalGib: 0
    property real usedGib: 0
    property int degrees: 0

    function openMonitor() {
        Quickshell.execDetached(["serpantinum", "ipc", "call", "floating", "showSystemUsage"]);
    }

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: {
            const t = text();
            const kib = key => Number(t.match(new RegExp(key + ":\\s+(\\d+)"))[1]);
            stats.totalGib = kib("MemTotal") / 1048576;
            stats.usedGib = stats.totalGib - kib("MemAvailable") / 1048576;
        }
    }
    FileView {
        id: sensor   // path is set later: the hwmon number changes between boots
        onLoaded: stats.degrees = Math.round(Number(text()) / 1000)
    }
    Process {
        running: true
        command: ["sh", "-c", "ls /sys/devices/pci0000:00/0000:00:18.3/hwmon/hwmon*/temp1_input"]
        stdout: StdioCollector { onStreamFinished: sensor.path = text.trim() }
    }
    Timer {
        interval: 5000; running: true; repeat: true
        onTriggered: { meminfo.reload(); if (sensor.path != "") sensor.reload(); }
    }

    BarItem {
        text: "􀫦  " + Math.floor(100 * stats.usedGib / Math.max(1, stats.totalGib)) + "%"
        tooltip: stats.usedGib.toFixed(1) + " of " + stats.totalGib.toFixed(1) + " GiB"
        color: Theme.dimmed
        onLeftClicked: stats.openMonitor()
    }
    BarItem {
        icon: Icons.temperature
        iconTrim: 5
        visible: stats.degrees > 0
        text: stats.degrees + "°"
        color: stats.degrees >= 90 ? Theme.alert : Theme.dimmed
        onLeftClicked: stats.openMonitor()
    }
}
