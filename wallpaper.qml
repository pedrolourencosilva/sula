// Only images are drawn here: no widget theme (7 MB), and no depth or stencil buffer (78 MB of
// graphics memory on three screens).
//@ pragma Env QT_QPA_PLATFORMTHEME=
//@ pragma Env QSG_TRANSIENT_IMAGES = 1
//@ pragma Env QSG_NO_DEPTH_BUFFER = 1
//@ pragma Env QSG_NO_STENCIL_BUFFER = 1
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common

// Draws the wallpaper, on every screen. A process of its own, which sula starts (Wallpapers), so
// that it stays there if the bar crashes. It shows the image named in WallpaperFile, and follows it.
ShellRoot {
    id: root
    settings.watchFiles: false   // editing sula does not blink the desktop

    // Only sula knows what a right click offers (DesktopMenu). Connected at the first one, and again when sula started anew.
    Socket {
        id: line
        property string waiting: ""
        path: Quickshell.env("SULA_DESKTOP_SOCKET") || Quickshell.env("XDG_RUNTIME_DIR") + "/sula-desktop.sock"
        onConnectedChanged: if (connected && waiting !== "") { write(waiting); flush(); waiting = ""; }
    }
    function tell(what, screen, at) {
        const text = [what, at.x, at.y, screen.name].join(" ") + "\n";
        if (line.connected) { line.write(text); line.flush(); }
        else if (what === "press") { line.waiting = text; line.connected = true; }
        else if (what === "click") Quickshell.execDetached(["qs", "ipc", "-c", "sula", "call", "desktop", "menu", screen.name, String(at.x), String(at.y)]);
    }

    property var windows: []
    // The pictures in use: one, or one for each screen ("One per screen").
    readonly property var paths: [...new Set(windows.map(w => w.path).filter(path => path))].sort()
    readonly property string wanted: paths.join("\n")
    onWantedChanged: measure()

    // Measure each file once; an output reads only enough pixels to cover itself.
    property var sizes: null   // by path
    function measure() {
        sizes = null;
        windows.forEach(w => { w.next?.destroy(); w.next = null; });   // the last one chosen wins
        if (paths.length) probe.exec(["sh", "-c", 'for f; do printf "%s\\t" "$f"; command -v magick >/dev/null && magick identify -ping -format "%w %h" "$f[0]"; echo; done', "sh", ...paths]);
    }
    Process {
        id: probe
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                for (const line of text.split("\n")) {
                    const [path, size] = line.split("\t");
                    const [width, height] = (size ?? "").split(" ").map(Number);
                    if (path) found[path] = Qt.size(width > 0 ? width : 0, height > 0 ? height : 0);
                }
                if (root.paths.some(path => !(path in found))) return;   // a file chosen since
                root.sizes = found;
                root.windows.forEach(w => w.load());
            }
        }
    }
    // All the screens change at once, when the last one has its image.
    function check() {
        if (!sizes || windows.some(w => w.next?.status === Image.Loading || w.capture)) return;
        if (WallpaperFile.transition !== "none") windows.forEach(w => w.compact());
        if (windows.every(w => !w.capture)) windows.forEach(w => w.change());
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
            WlrLayershell.namespace: "sula-wallpaper"
            color: "black"
            ClickGuard {}
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onPressed: e => root.tell("press", win.screen, e)
                onReleased: if (!containsMouse) root.tell("leave", win.screen, Qt.point(0, 0))
                onCanceled: root.tell("leave", win.screen, Qt.point(0, 0))
                onClicked: e => root.tell("click", win.screen, e)
            }

            readonly property size outputSize: Qt.size(Math.round(screen.width * screen.devicePixelRatio),
                                                        Math.round(screen.height * screen.devicePixelRatio))
            property var shown: []    // bottom first: more than one only during a change
            property var next: null   // still loading
            property var capture: null
            readonly property string path: WallpaperFile.pathFor(screen.name)
            Component.onCompleted: root.windows = [...root.windows, win]
            // Only once it is shown: before, Qt reads the image again when the window takes the
            // screen's scale.
            onBackingWindowVisibleChanged: {
                if (backingWindowVisible) Qt.callLater(win.load);
                else if (capture) {
                    capture.destroy();
                    capture = null;
                    Qt.callLater(root.check);
                }
            }
            onOutputSizeChanged: if (backingWindowVisible) Qt.callLater(win.load)
            Component.onDestruction: {
                root.windows = root.windows.filter(w => w !== win);
                Qt.callLater(root.check);
            }
            function load() {
                if (!backingWindowVisible || !root.sizes?.[path] || outputSize.width < 1 || outputSize.height < 1) return;
                const original = root.sizes[path];
                // Preserve the crop and let the GPU enlarge a small original. Without magick,
                // bound the read to the output, as before.
                const scale = Math.min(1, Math.max(outputSize.width / original.width, outputSize.height / original.height));
                const bounded = original.width > 0 && original.height > 0
                    ? Qt.size(Math.max(1, Math.round(original.width * scale)), Math.max(1, Math.round(original.height * scale)))
                    : outputSize;
                const url = "file://" + path.split("/").map(encodeURIComponent).join("/");
                const current = next ?? shown[shown.length - 1];
                if (current?.requestedSize === bounded && current.source.toString() === url) return;
                next?.destroy();   // the last one chosen wins, with no queue
                next = picture.createObject(stack, { source: url, requestedSize: bounded });
                Qt.callLater(root.check);
            }
            function compact() {
                // Two images are cheaper than an extra render pass. Flatten only when another
                // interruption would leave more than three full-size images on the output.
                if (!backingWindowVisible || next?.status !== Image.Ready || shown.length < 3) return;
                shown.forEach(i => i.freeze());
                capture = snapshot.createObject(win.contentItem);
            }
            function captured(frame) {
                if (capture !== frame) return;
                frame.sourceItem = empty;
                frame.parent = stack;
                shown.forEach(i => i.destroy());
                shown = [frame];
                capture = null;
                Qt.callLater(root.check);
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
                uploads.restart();   // the image is on the GPU: 64 MB on three screens
            }
            function settled(image) {   // it covers the ones below
                const at = shown.indexOf(image);
                if (at < 1) return;
                shown.slice(0, at).forEach(i => i.destroy());
                shown = shown.slice(at);
            }

            Item { id: stack; anchors.fill: parent }
            FreeUploads { id: uploads; inside: stack }
            // A frozen ShaderEffectSource keeps its texture when its source changes. The empty
            // item lets the captured frame stay visible after the old images are freed.
            Item { id: empty; anchors.fill: parent }
            Component {
                id: snapshot
                ShaderEffectSource {
                    id: frame
                    anchors.fill: parent
                    sourceItem: stack
                    hideSource: sourceItem === stack
                    live: false
                    samples: 1
                    textureSize: win.outputSize
                    function freeze() {}
                    Component.onCompleted: scheduleUpdate()
                    onScheduledUpdateCompleted: win.captured(frame)
                }
            }

            Component {
                id: picture
                Image {
                    id: image
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    // Sharing through the cache left the other windows blank. Keep the requested
                    // size for this image even while the next file is being measured.
                    required property size requestedSize
                    sourceSize: requestedSize
                    cache: false
                    visible: opacity > 0
                    opacity: Math.max(0, Math.min(1, fade.value))
                    onStatusChanged: if (status === Image.Ready || status === Image.Error) Qt.callLater(root.check)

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
