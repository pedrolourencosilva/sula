//@ pragma Env QSG_TRANSIENT_IMAGES = 1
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
    onPathChanged: measure()
    Component.onCompleted: if (size.width === 0 && !probe.running) measure()

    // The size every screen reads the image at: enough to cover the largest of them, and never larger
    // than the file (a small one is enlarged by the GPU, so memory holds only the file's pixels). Qt
    // enlarges a smaller file up to sourceSize and keeps that copy while it shows: 39 MB for a
    // 2000x1335 image on a 4K screen, against 11.
    property size size: Qt.size(0, 0)   // the size it is read at; empty while the file is measured
    function measure() {
        size = Qt.size(0, 0);
        windows.forEach(w => { w.next?.destroy(); w.next = null; });   // the last one chosen wins
        if (path) probe.exec(["sh", "-c", 'printf "%s\\n" "$1"; command -v magick >/dev/null && exec magick identify -ping -format "%w %h" "$1[0]"', "sh", path]);
    }
    function measured(width, height) {
        let scale = 0, wide = 0, high = 0;
        for (const screen of Quickshell.screens) {
            const w = Math.round(screen.width * screen.devicePixelRatio), h = Math.round(screen.height * screen.devicePixelRatio);
            wide = Math.max(wide, w);
            high = Math.max(high, h);
            scale = Math.max(scale, w / width, h / height);
        }
        // Without its size (no magick): the largest screen, as before.
        size = width > 0 && height > 0 ? Qt.size(Math.round(width * Math.min(1, scale)), Math.round(height * Math.min(1, scale)))
                                       : Qt.size(wide, high);
        windows.forEach(w => w.load());
    }
    Process {
        id: probe
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                if (lines[0] !== root.path) return;   // a file chosen since
                const [width, height] = (lines[1] ?? "").split(" ").map(Number);
                root.measured(width, height);
            }
        }
    }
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
            // Only once it is shown: before, Qt reads the image again when the window takes the
            // screen's scale.
            onBackingWindowVisibleChanged: if (backingWindowVisible && !next && shown.length === 0) load()
            Component.onDestruction: root.windows = root.windows.filter(w => w !== win)
            function load() {
                if (!backingWindowVisible || root.size.width === 0) return;   // or the file is still being measured
                next?.destroy();   // the last one chosen wins, with no queue
                next = root.path ? picture.createObject(win.contentItem, { source: "file://" + root.path.split("/").map(encodeURIComponent).join("/"), sourceSize: root.size }) : null;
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
                    asynchronous: true
                    // One copy per screen: shared through the cache, the windows on the other screens
                    // drew nothing. sourceSize is given once, at creation: bound to root.size, the one
                    // on show would be read again at the size of the next one.
                    cache: false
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
