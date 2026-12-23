import QtQuick
import QtQuick.Effects
import Quickshell.Io
import qs.common

// The wallpaper again, behind the floating bar, while another workspace slides in: the windows pass under it, not under the
// text (Pedro, 2026-12-23). The same pixels as the wallpaper itself, so it comes and goes with nothing to see. Only
// the rows it covers are kept, about 1 MB at 4K. Without ImageMagick the size of the image is not known, and there is none.
Item {
    id: behind
    required property var screen
    readonly property string path: WallpaperFile.pathFor(screen.name)
    readonly property size output: Qt.size(Math.round(screen.width * screen.devicePixelRatio), Math.round(screen.height * screen.devicePixelRatio))

    function pass() {
        if (rows.status !== Image.Ready) return;
        shown.target = 1;
        shown.snap();   // over the wallpaper it changes nothing; the windows have hardly moved yet
        slide.restart();
    }
    Timer { id: slide; interval: 900; onTriggered: shown.target = 0 }   // Hyprland does not say when the slide ends
    Spring { id: shown }
    Timer { id: warm; interval: 300 }   // drawn once, unseen: the first time takes some frames

    property size original: Qt.size(0, 0)
    onPathChanged: measure()
    Component.onCompleted: measure()
    function measure() {
        original = Qt.size(0, 0);
        if (path !== "") probe.exec(["sh", "-c", 'command -v magick >/dev/null && exec magick identify -ping -format "%w %h" "$1[0]"', "sh", path]);
    }
    Process {
        id: probe
        stdout: StdioCollector {
            onStreamFinished: {
                const [width, height] = text.trim().split(" ").map(Number);
                if (width > 0 && height > 0) behind.original = Qt.size(width, height);
            }
        }
    }

    // As wallpaper.qml reads it and crops it
    readonly property bool known: original.width > 0 && output.width > 0
    readonly property real cover: known ? Math.max(output.width / original.width, output.height / original.height) : 1
    readonly property size bounded: Qt.size(Math.max(1, Math.round(original.width * Math.min(1, cover))), Math.max(1, Math.round(original.height * Math.min(1, cover))))
    readonly property real times: Math.max(output.width / bounded.width, output.height / bounded.height)   // what is left to enlarge
    readonly property real above: (bounded.height * times - output.height) / 2   // cropped, in pixels of the screen
    readonly property int first: Math.floor(above / times)
    readonly property int count: Math.min(bounded.height - first, Math.ceil(height * screen.devicePixelRatio / times) + 2)

    Item {
        id: picture
        anchors.fill: parent
        clip: true
        visible: false
        layer.enabled: result.visible
        Image {
            id: rows
            readonly property real unit: behind.times / behind.screen.devicePixelRatio
            source: behind.known && behind.height > 0 ? GlassPaper.address(behind.path) : ""
            sourceSize: behind.bounded
            sourceClipRect: Qt.rect(0, behind.first, behind.bounded.width, behind.count)
            asynchronous: true
            cache: false
            onStatusChanged: if (status === Image.Ready) warm.start()
            x: (behind.width - width) / 2
            y: -(behind.above - behind.first * behind.times) / behind.screen.devicePixelRatio
            width: behind.bounded.width * unit
            height: behind.count * unit
        }
    }
    Rectangle {   // whole behind the text, then the windows come out little by little
        id: edge
        anchors.fill: parent
        visible: false
        layer.enabled: result.visible
        gradient: Gradient {
            GradientStop { position: 0.6; color: "white" }
            GradientStop { position: 1; color: "transparent" }
        }
    }
    MultiEffect {
        id: result
        anchors.fill: parent
        visible: shown.value > 0.005 || warm.running
        opacity: Math.max(0.0015, Math.min(1, shown.value))
        source: picture
        maskEnabled: true
        maskSource: edge
        maskThresholdMin: 0
        maskSpreadAtMin: 1
        autoPaddingEnabled: false
    }
}
