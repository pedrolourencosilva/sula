pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The tone of the bar, and of the menus where they meet it. Theme.background, made denser only
// over a light wallpaper, so that dimmed text keeps 4.5:1 against the brightest part behind the
// bar, up to the density of the bottom of a menu. Read once per wallpaper from a small decode of
// the top of the image: nothing runs at rest.
Singleton {
    id: tone

    readonly property color color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, alpha.value)
    Spring { id: alpha; target: Theme.background.a }

    function linear(c) { return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
    function luminance(r, g, b) { return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b); }
    // The least glass over `behind` (r, g, b, 0 to 1) that keeps Theme.dimmed readable.
    function needed(behind) {
        const glass = Theme.background, ink = Theme.dimmed;
        for (let a = glass.a; a < Theme.menuGlass.a; a += 0.01) {
            const under = [glass.r, glass.g, glass.b].map((c, i) => c * a + behind[i] * (1 - a));
            const over = under.map(c => ink.a + c * (1 - ink.a));   // the ink is white
            const ratio = (luminance(...over) + 0.05) / (luminance(...under) + 0.05);
            if (ratio >= 4.5) return a;
        }
        return Theme.menuGlass.a;
    }

    Process {
        id: sample
        // The top of the image as the screens crop it (16:9), in 16 cells along the bar.
        command: ["sh", "-c", `
            command -v magick >/dev/null || exit 0
            exec nice -n 15 magick -define jpeg:size=480x270 "$1" -resize 480x270^ -gravity center -extent 480x270 \\
                -gravity north -crop 100%x5%+0+0 +repage -scale '16x1!' -depth 8 txt:-
        `, "sh", WallpaperFile.path]
        stdout: StdioCollector {
            onStreamFinished: {
                const cells = [], pixel = /#([0-9A-F]{2})([0-9A-F]{2})([0-9A-F]{2})/gi;   // grey images have one channel; the hex has three
                for (let m = pixel.exec(text); m; m = pixel.exec(text)) cells.push([1, 2, 3].map(i => parseInt(m[i], 16) / 255));   // no matchAll in this engine
                if (cells.length === 0) return;
                alpha.target = Math.max(...cells.map(c => tone.needed(c)));
            }
        }
    }
    readonly property string wallpaper: WallpaperFile.path
    onWallpaperChanged: if (wallpaper !== "") sample.running = true
    Component.onCompleted: if (wallpaper !== "") sample.running = true
}
