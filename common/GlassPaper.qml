pragma Singleton
import QtQuick
import Quickshell
import qs.common.options

// The small wallpaper the liquid glass draws with, kept read. Every glass asks for this same source and
// width, so Qt gives them this one: with nothing holding it, each menu read the picture again as it
// opened, and waited 30 to 50 ms for it (measured). About 4 MB, only with Liquid.
Singleton {
    readonly property int width: 1280
    readonly property int fineWidth: 2560   // where it is drawn large; read only while it is
    readonly property string source: address(WallpaperFile.path)
    function address(path) { return path === "" ? "" : "file://" + path.split("/").map(encodeURIComponent).join("/"); }
    // Another wallpaper: the glass goes to it with the desktop, not before. The process that draws it says when it starts
    // (DesktopMenu has the socket); after 4 s the glass goes on without it, as BarTone.
    readonly property string wanted: [WallpaperFile.path, WallpaperFile.perDisplay ? JSON.stringify(WallpaperFile.assignments) : ""].join("\n")
    property string begun: ""
    readonly property bool held: begun !== wanted
    readonly property bool turning: held || motion.running
    // In steps: the picture is soft, they do not show, and each one has every glass drawn again while the desktop needs the GPU.
    readonly property real come: Math.max(0, Math.min(1, Math.round(motion.value * steps) / steps))
    readonly property int steps: 16
    signal turned()   // the glasses keep what they show under the new one
    function begin(path) { if (path === WallpaperFile.path) go(); }
    function go() {
        late.stop();
        if (!held) return;
        begun = wanted;
        motion.stop();
        motion.velocity = 0;
        motion.value = 0;
        if (WallpaperFile.transition === "none") motion.snap();
        else motion.start();
        turned();
    }
    onWantedChanged: if (begun === "" || WallpaperFile.path === "") begun = wanted; else late.restart()
    Component.onCompleted: begun = wanted
    readonly property Spring motion: Spring { target: 1 }
    readonly property Timer late: Timer { interval: 4000; onTriggered: GlassPaper.go() }

    readonly property Image kept: Image {
        source: Options.liquid ? GlassPaper.source : ""
        sourceSize.width: GlassPaper.width
        asynchronous: true
        retainWhileLoading: true
    }
}
