import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common

// Draws the wallpaper, on every screen. A process of its own, which kyma starts (Wallpapers), so
// that it stays there if the bar crashes. It shows the image named in WallpaperFile, and follows it.
ShellRoot {
    id: root
    settings.watchFiles: false   // editing kyma does not blink the desktop

    property var windows: []
    readonly property string path: WallpaperFile.path
    onPathChanged: windows.forEach(w => w.load())
    // The size of the largest screen, for all of them: that way the image is read once, and shared.
    readonly property size size: Qt.size(Math.max(...windows.map(w => w.pixels.width), 1), Math.max(...windows.map(w => w.pixels.height), 1))
    readonly property bool ready: windows.length === Quickshell.screens.length && windows.every(w => w.backingWindowVisible)
    onReadyChanged: if (ready) windows.forEach(w => { if (!w.next && w.shown.length === 0) w.load(); })

    // All the screens change at once, when the last one has its image.
    function check() {
        if (windows.every(w => w.next?.status !== Image.Loading)) windows.forEach(w => w.change());
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "kyma-wallpaper"
            color: "black"
            mask: Region {}

            property var shown: []    // bottom first: more than one only during a change
            property var next: null   // still loading
            Component.onCompleted: root.windows = [...root.windows, win]
            Component.onDestruction: root.windows = root.windows.filter(w => w !== win)
            readonly property size pixels: Qt.size(Math.round(width * devicePixelRatio), Math.round(height * devicePixelRatio))

            function load() {
                if (!root.ready) return;
                next?.destroy();   // the last one chosen wins, with no queue
                next = root.path ? picture.createObject(win.contentItem, { source: "file://" + root.path.split("/").map(encodeURIComponent).join("/") }) : null;
            }
            function change() {
                if (!next) return;
                const image = next;
                next = null;
                if (image.status !== Image.Ready) { image.destroy(); return; }   // not an image: the old one stays
                image.z = shown.length > 0 ? shown[shown.length - 1].z + 1 : 0;
                shown.forEach(i => i.freeze());   // never two moving: this one starts from what is on screen
                shown = [...shown, image];
                image.enter(shown.length > 1 && WallpaperFile.transition !== "none");
            }
            function settled(image) {   // it covers the ones below
                const at = shown.indexOf(image);
                if (at < 1) return;
                shown.slice(0, at).forEach(i => i.destroy());
                shown = shown.slice(at);
            }

            Component {
                id: picture
                Image {
                    id: image
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: root.size
                    asynchronous: true
                    visible: opacity > 0
                    opacity: Math.max(0, Math.min(1, fade.value))
                    onStatusChanged: if (status === Image.Ready || status === Image.Error) root.check()

                    function enter(animated) {
                        fade.target = 1;
                        if (!animated) fade.snap();
                    }
                    function freeze() { fade.stop(); }
                    Spring {
                        id: fade
                        onRunningChanged: if (!running && value === 1) win.settled(image)
                        onValueChanged: if (!running && value === 1) win.settled(image)
                    }
                }
            }
        }
    }
}
