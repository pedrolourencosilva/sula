pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common.options

// The colour of the bottom of the wallpaper, for the bar and menus. Read
// once per wallpaper, only if something wants it, from a small decode of the image; without
// ImageMagick it stays unknown. Every screen shows the same image, so one colour serves them all.
Singleton {
    id: tint

    readonly property bool wanted: Options.tone === "wallpaper" || viewers > 0
                                   || [Options.liquidOptic, Options.levelOptic, Options.dockOptic].includes("tinted")   // a glass in its colour
    property int viewers: 0   // the settings, while they show it among the colours
    readonly property string wallpaper: WallpaperFile.path
    property bool known: false
    property real hue: 0
    property real saturation: 0

    // Read, it waits for the new wallpaper to start to come in, to change with it.
    property var found: null
    function take() {
        if (found === null || GlassPaper.held) return;
        hue = Math.max(0, found.hslHue);   // -1 for a grey
        saturation = found.hslSaturation;
        known = true;
        found = null;
    }
    Connections { target: GlassPaper; function onTurned() { tint.take(); } }

    function read() { if (wanted && wallpaper !== "") sample.running = true; }
    onWantedChanged: read()
    onWallpaperChanged: read()
    Component.onCompleted: read()

    Process {
        id: sample
        command: ["sh", "-c", `
            command -v magick >/dev/null || exit 0
            exec nice -n 15 magick -define jpeg:size=480x270 "$1" -resize 480x270^ -gravity south -crop 50%x15%+0+0 +repage \\
                -resize '1x1!' -format '%[fx:r] %[fx:g] %[fx:b]' info:
        `, "sh", WallpaperFile.path]
        stdout: StdioCollector {
            onStreamFinished: {
                const [r, g, b] = text.trim().split(" ").map(Number);
                if ([r, g, b].some(v => v === undefined || isNaN(v))) return;
                tint.found = Qt.rgba(r, g, b, 1);
                tint.take();
            }
        }
    }
}
