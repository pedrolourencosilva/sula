import QtQuick
import Quickshell
import Quickshell.Io

// The brightness of the laptop's screen. Follows the file, so it sees the keys too.
Scope {
    id: backlight
    property real max: 0      // 0 = not known yet, or a computer without one
    property real value: 0    // 0 to 1
    property bool held: false // true = do not follow the file
    property real wanted: -1  // asked for while brightnessctl was still busy

    function set(to) {
        value = Math.max(0.01, to);   // never fully dark
        if (dim.running) { wanted = value; return; }
        dim.command = ["brightnessctl", "-q", "-c", "backlight", "set", Math.round(value * 100) + "%"];
        dim.running = true;
    }

    Process {
        running: true
        command: ["brightnessctl", "-m", "-c", "backlight"]   // name,class,now,percent,max
        stdout: StdioCollector {
            onStreamFinished: {
                const [name, , now, , max] = text.trim().split(",");
                if (!max) return;
                backlight.value = Number(now) / Number(max);
                backlight.max = Number(max);
                file.path = "/sys/class/backlight/" + name + "/brightness";
            }
        }
    }
    Process {
        id: dim
        onExited: {
            const value = backlight.wanted;
            backlight.wanted = -1;
            if (value >= 0) backlight.set(value);
        }
    }
    FileView {
        id: file
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const now = Number(text());
            if (backlight.max > 0 && !backlight.held && !dim.running) backlight.value = now / backlight.max;
        }
    }
}
