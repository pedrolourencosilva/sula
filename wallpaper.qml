// Only images are drawn here: no widget theme (7 MB), and no depth or stencil buffer (78 MB of
// graphics memory on three screens). Nor an atlas: Qt makes one as large as the window for images
// smaller than it, up to 128 MB for a 4K screen with a scale.
//@ pragma Env QT_QPA_PLATFORMTHEME=
//@ pragma Env QSG_TRANSIENT_IMAGES = 1
//@ pragma Env QSG_NO_DEPTH_BUFFER = 1
//@ pragma Env QSG_NO_STENCIL_BUFFER = 1
//@ pragma Env QSG_ATLAS_SIZE_LIMIT = 1
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.common.options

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

    // The glass, and Light or Dark, wait for the end of the fade (BarTone).
    readonly property string settled: !sizes || windows.some(w => w.next || w.capture || w.shown.length !== 1) ? "" : WallpaperFile.path
    onSettledChanged: Qt.callLater(rest)   // after all that a new path changes
    function rest() { if (settled !== "") say("still", settled); }
    function say(what, path) {
        const text = what + " " + path + "\n";
        if (line.connected) { line.write(text); line.flush(); }
        else { line.waiting = text; line.connected = true; }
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
    // All the screens change at once, when the last one has its image, on the GPU too: sent there by the first frame of the
    // fade, it held that frame for 60 to 90 ms at 4K. A screen that is off draws nothing: the others wait a little for it.
    function check() {
        if (!sizes || windows.some(w => w.next?.status === Image.Loading || w.capture)) return;
        const cold = windows.filter(w => w.next?.status === Image.Ready && w.next.drawn < 3);
        if (cold.length && !patience.over) {
            cold.forEach(w => { if (w.next.drawn === 0) w.next.drawn = 1; });
            if (!patience.running) patience.start();
            return;
        }
        patience.stop();
        patience.over = false;
        if (WallpaperFile.transition !== "none") windows.forEach(w => w.compact());
        if (windows.every(w => !w.capture)) {
            if (windows.some(w => w.next)) say("fade", WallpaperFile.path);   // the glass goes with it (GlassPaper)
            windows.forEach(w => w.change());
        }
    }

    Timer {
        id: patience
        property bool over: false
        interval: 300
        onTriggered: { over = true; root.check(); }
    }

    // Hyprland blurs the whole screen again each time the surface of a background layer changes: done for every frame, that was
    // most of a change (measured: 30 frames a second on three screens, and 80 without it). The surfaces inside a layer
    // do not count. So the layer is one point, in the last corner, and the picture hangs back from it over the screen: from any
    // other corner Hyprland squeezes it into the layer. The glass of the windows follows when that point changes: a few times in a fade (`follow`),
    // and once more when all is still.
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { bottom: true; right: true }
            implicitWidth: 1
            implicitHeight: 1
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "sula-wallpaper"
            color: "black"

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
                next = picture.createObject(stack, { source: url, requestedSize: bounded, z: shown.length > 0 ? shown[shown.length - 1].z + 1 : 0 });
                Qt.callLater(root.check);
            }
            function compact() {
                // Two images are cheaper than an extra render pass. Flatten only when another
                // interruption would leave more than three full-size images on the output.
                if (!backingWindowVisible || next?.status !== Image.Ready || shown.length < 3) return;
                shown.forEach(i => i.freeze());
                capture = snapshot.createObject(view.contentItem);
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
                // Each screen's glass at its own moment: the blurs of all in the same frame would hold it.
                blurred = -glassStep * root.windows.indexOf(win) / root.windows.length;
                shown.forEach(i => i.freeze());   // never two moving: this one starts from what is on screen
                shown = [...shown, image];
                settling.restart();
                image.enter(shown.length > 1 && WallpaperFile.transition !== "none");
                uploads.restart();   // the image is on the GPU: 64 MB on three screens
            }
            // By how far the fade went, not by the time: its long end hardly changes the glass.
            readonly property real glassStep: 1 / 3
            property real blurred: 0
            function follow(at) {
                if (at - blurred < glassStep) return;
                blurred = at;
                point.odd = !point.odd;
            }
            function settled(image) {   // it covers the ones below
                const at = shown.indexOf(image);
                if (at < 1) return;
                shown.slice(0, at).forEach(i => i.destroy());
                shown = shown.slice(at);
            }

            WindowContainer {
                x: win.width - win.screen.width
                y: win.height - win.screen.height
                width: win.screen.width + (view.wider ? 1 : 0)
                height: win.screen.height
                window: Window {
                    id: view
                    color: "black"
                    // The screen's copies that a fade leaves (3 or 4, 33 MB each at 4K) are given back when the window changes
                    // size: one frame a point wider, which Hyprland squeezes back into the screen.
                    property bool wider: false
                    onFrameSwapped: {
                        if (wider) { wider = false; return; }
                        const image = win.next;
                        if (image?.drawn > 0 && image.drawn < 3 && ++image.drawn === 3) root.check();   // the first may have been on its way already
                    }
                    ClickGuard {}
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.RightButton
                        onPressed: e => root.tell("press", win.screen, e)
                        onReleased: if (!containsMouse) root.tell("leave", win.screen, Qt.point(0, 0))
                        onCanceled: root.tell("leave", win.screen, Qt.point(0, 0))
                        onClicked: e => root.tell("click", win.screen, e)
                    }
                    Item { id: stack; anchors.fill: parent; visible: !blend.item }
                    FreeUploads { id: uploads; inside: stack; onTriggered: view.wider = true }
                    // A frozen ShaderEffectSource keeps its texture when its source changes. The empty
                    // item lets the captured frame stay visible after the old images are freed.
                    Item { id: empty; anchors.fill: parent }
                    // Two images, as nearly every change has, are drawn in one pass (common/fade.frag): a third less for the GPU
                    // than one over the other. Made while the new one is still unseen. With more, the stack draws them.
                    Loader {
                        id: blend
                        readonly property var pair: win.capture ? [] : win.next?.drawn > 0 ? [...win.shown, win.next] : win.shown
                        anchors.fill: parent
                        active: pair.length === 2 && pair.every(i => i.implicitWidth > 0)   // not a captured frame
                        sourceComponent: ShaderEffect {
                            property var under: blend.pair[0]
                            property var over: blend.pair[1]
                            property real t: over?.come ?? 1
                            property vector2d a: part(under)
                            property vector2d b: part(over)
                            function part(image) {
                                if (!image) return Qt.vector2d(1, 1);
                                const scale = Math.max(width / image.implicitWidth, height / image.implicitHeight);
                                return Qt.vector2d(width / scale / image.implicitWidth, height / scale / image.implicitHeight);
                            }
                            blending: false
                            fragmentShader: Qt.resolvedUrl("common/fade.frag.qsb")
                        }
                    }
                }
            }
            Rectangle { id: point; property bool odd: false; anchors.fill: parent; color: odd ? "#010101" : "black" }
            // Started by what changes the picture, never by its frames: a change of the point has the window inside draw too.
            Timer { id: settling; interval: 100; onTriggered: point.odd = !point.odd }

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
                    property int drawn: 0   // frames, too faint to see, before it comes in
                    readonly property real come: Math.max(0, Math.min(1, fade.value))
                    opacity: come > 0 ? come : 0.0008 * Math.min(2, drawn)
                    onStatusChanged: if (status === Image.Ready || status === Image.Error) Qt.callLater(root.check)

                    function enter(animated) {
                        fade.target = 1;
                        if (!animated) fade.snap();
                    }
                    function freeze() { fade.stop(); }
                    Spring {
                        id: fade
                        onRunningChanged: if (!running && value === 1) win.settled(image)
                        onValueChanged: {
                            settling.restart();
                            if (!running && value === 1) win.settled(image);
                            else if (running) win.follow(value);
                        }
                    }
                }
            }
        }
    }
}
