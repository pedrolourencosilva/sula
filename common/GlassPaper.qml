pragma Singleton
import QtQuick
import Quickshell
import qs.options

// The small wallpaper the liquid glass draws with, kept read. Every glass asks for this same source and
// width, so Qt gives them this one: with nothing holding it, each menu read the picture again as it
// opened, and waited 30 to 50 ms for it (measured 2026-12-22). About 4 MB, only with Liquid.
Singleton {
    readonly property int width: 1280
    readonly property int fineWidth: 2560   // where it is drawn large; read only while it is
    readonly property string source: address(WallpaperFile.path)
    function address(path) { return path === "" ? "" : "file://" + path.split("/").map(encodeURIComponent).join("/"); }
    readonly property Image kept: Image {
        source: Options.liquid ? GlassPaper.source : ""
        sourceSize.width: GlassPaper.width
        asynchronous: true
        retainWhileLoading: true
    }
}
