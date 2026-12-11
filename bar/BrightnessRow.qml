import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.common

// Brightness of the laptop's screen: icon, slider and percentage.
RowLayout {
    id: row

    spacing: 10
    Layout.fillWidth: true

    property real maxBrightness: 0    // 0 = not known yet
    property real brightness: 0       // 0 to 1, as shown
    property real wanted: -1          // asked for while brightnessctl was still busy

    function setBrightness(value) {
        brightness = Math.max(0.01, value);   // never fully dark
        if (dim.running) { wanted = brightness; return; }
        dim.command = ["brightnessctl", "-q", "-c", "backlight", "set", Math.round(brightness * 100) + "%"];
        dim.running = true;
    }

    Process {
        running: true
        command: ["brightnessctl", "-m", "-c", "backlight"]   // name,class,now,percent,max
        stdout: StdioCollector {
            onStreamFinished: {
                const [name, , now, , max] = text.trim().split(",");
                if (!max) return;
                row.maxBrightness = Number(max);
                row.brightness = Number(now) / Number(max);
                brightnessFile.path = "/sys/class/backlight/" + name + "/brightness";
            }
        }
    }
    Process {
        id: dim
        onExited: {
            const value = row.wanted;
            row.wanted = -1;
            if (value >= 0) row.setBrightness(value);
        }
    }
    FileView {   // follows the brightness keys
        id: brightnessFile
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const now = Number(text());
            if (row.maxBrightness > 0 && !slider.dragging && !dim.running) row.brightness = now / row.maxBrightness;
        }
    }

    Icon {
        path: Icons.brightness
        color: Theme.text
        Layout.preferredWidth: width
        Layout.preferredHeight: height
    }
    Slider {
        id: slider
        property bool dragging: false
        Layout.fillWidth: true
        value: row.brightness
        onMoved: value => { dragging = true; row.setBrightness(value); }
        onSettled: dragging = false
    }
    Label {
        text: Math.round(row.brightness * 100)
        color: Theme.dimmed
        horizontalAlignment: Text.AlignRight
        Layout.preferredWidth: 26
    }
}
