pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Memory and CPU temperature, read every 5 seconds for the bar, or every 2 while the
// system menu is open. The menu reads the rest itself, each time this ticks.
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
            [ -r "$gpu/gpu_busy_percent" ] && echo "gpu $gpu/gpu_busy_percent"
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
        onTriggered: { sensors.read(); sensors.ticked(); }
    }
}
