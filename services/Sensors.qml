pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Keep the existing memory and temperature cadence. Sample CPU and GPU load
// on the same tick while a consumer has requested the corresponding metric.
Singleton {
    id: sensors

    property int watchers: 0   // menus open
    readonly property bool watched: watchers > 0
    signal ticked()

    property real totalGib: 0
    property real usedGib: 0
    property real swapTotalGib: 0
    property real swapUsedGib: 0
    property int degrees: 0       // 0 = no sensor
    property string gpuPath: ""   // how busy the graphics are; empty if they do not tell (only AMD's do)
    readonly property bool memoryAvailable: totalGib > 0
    readonly property bool temperatureAvailable: degrees > 0
    readonly property bool gpuAvailable: gpuPath !== ""
    readonly property int cpuPercent: load.cpuPercent
    readonly property int gpuPercent: load.gpuPercent

    // Keep and call the returned release function when the consumer stops showing
    // this metric. Each subscription can be released independently.
    function acquire(metric: string): var {
        if (metric !== "cpu" && metric !== "gpu") return null;
        const key = metric === "cpu" ? "cpuUsers" : "gpuUsers";
        load[key]++;
        let held = true;
        return () => {
            if (!held) return;
            held = false;
            load[key]--;
        };
    }

    QtObject {
        id: load
        property int cpuUsers: 0
        property int gpuUsers: 0
        property int cpuPercent: -1
        property int gpuPercent: -1
        property var previous: null
        readonly property bool cpuActive: cpuUsers > 0
        readonly property bool gpuActive: gpuUsers > 0 && sensors.gpuAvailable

        onCpuActiveChanged: {
            if (cpuActive) return;
            cpuFollowup.stop();
            previous = null;
            cpuPercent = -1;
        }
        onGpuActiveChanged: if (!gpuActive) gpuPercent = -1
    }

    function read() {
        meminfo.reload();
        if (sensor.path != "") sensor.reload();
    }
    onWatchedChanged: if (watched) read()

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: {
            const t = text();
            const gib = key => Number(t.match(new RegExp(key + ":\\s+(\\d+)"))?.[1] ?? 0) / 1048576;
            sensors.totalGib = gib("MemTotal");
            sensors.usedGib = sensors.totalGib - gib("MemAvailable");
            sensors.swapTotalGib = gib("SwapTotal");
            sensors.swapUsedGib = sensors.swapTotalGib - gib("SwapFree");
        }
    }
    FileView {
        id: sensor
        printErrors: false
        onLoaded: sensors.degrees = Math.round(Number(text()) / 1000)
        onLoadFailed: sensors.degrees = 0
    }

    FileView {
        id: cpuCounter
        path: load.cpuActive ? "/proc/stat" : ""
        printErrors: false
        blockLoading: false
        onLoaded: {
            if (!load.cpuActive) return;
            const fields = text().split("\n", 1)[0].trim().split(/\s+/);
            const counters = fields.slice(1, 9).map(Number);
            if (fields[0] !== "cpu" || counters.length < 4
                    || !counters.every(n => Number.isSafeInteger(n) && n >= 0)) {
                load.previous = null;
                load.cpuPercent = -1;
                return;
            }
            const total = counters.reduce((sum, n) => sum + n, 0);
            const idle = counters[3] + (counters[4] ?? 0);
            const previous = load.previous;
            load.previous = {total, idle};
            if (!previous) {
                if (!cpuFollowup.running) cpuFollowup.start();
                return;
            }
            const elapsed = total - previous.total;
            const idleDelta = idle - previous.idle;
            load.cpuPercent = elapsed > 0 && idleDelta >= 0 && idleDelta <= elapsed
                ? Math.round(100 * (elapsed - idleDelta) / elapsed) : -1;
        }
        onLoadFailed: {
            load.previous = null;
            load.cpuPercent = -1;
        }
    }
    Timer {
        id: cpuFollowup
        interval: 300
        onTriggered: if (load.cpuActive) cpuCounter.reload()
    }
    FileView {
        id: gpuCounter
        path: load.gpuActive ? sensors.gpuPath : ""
        printErrors: false
        blockLoading: false
        onLoaded: {
            if (!load.gpuActive) return;
            const value = text().trim();
            const percent = Number(value);
            load.gpuPercent = /^\d+$/.test(value) && percent <= 100 ? percent : -1;
        }
        onLoadFailed: load.gpuPercent = -1
    }

    // Finds the files once: their numbers change between boots. Of several graphics cards,
    // only the main one counts: reading another could wake it up, or mislead.
    Process {
        running: true
        command: ["sh", "-c", `
            for name in k10temp zenpower coretemp cpu_thermal; do
                for h in /sys/class/hwmon/hwmon*; do
                    read -r x < $h/name && [ "$x" = $name ] || continue
                    temp=
                    for wanted in Tdie Tctl "Package id 0"; do
                        for l in $h/temp*_label; do
                            [ -e "$l" ] && read -r x < "$l" && [ "$x" = "$wanted" ] && temp=\${l%_label}_input && break 2
                        done
                    done
                    [ -n "$temp" ] || for temp in $h/temp*_input; do break; done
                    [ -r "$temp" ] && echo "temp $temp" && break 2
                done
            done
            gpu=
            for c in /sys/class/drm/card*/device; do
                [ -n "$gpu" ] || gpu=$c
                [ -r $c/boot_vga ] && read -r x < $c/boot_vga && [ "$x" = 1 ] && gpu=$c && break
            done
            [ -n "$gpu" ] && [ -r "$gpu/gpu_busy_percent" ] && echo "gpu $gpu/gpu_busy_percent"
        `]
        stdout: SplitParser {
            onRead: line => {
                const [what, path] = line.split(" ");
                if (what === "temp") sensor.path = path;
                else if (what === "gpu") sensors.gpuPath = path;
            }
        }
    }
    Timer {
        interval: sensors.watched ? 2000 : 5000
        running: true
        repeat: true
        onTriggered: {
            sensors.read();
            if (load.cpuActive && !cpuFollowup.running) cpuCounter.reload();
            if (load.gpuActive) gpuCounter.reload();
            sensors.ticked();
        }
    }
}
