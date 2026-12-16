import QtQuick
import Quickshell.Wayland
import qs.common

// The liquid glass of the bar and of what hangs from it (common/hang.frag).
ShaderEffect {
    id: glass
    required property var screen
    property var pieces: []          // what hangs: Qt.vector4d(left, right, bottom, corner), from the left of the screen
    property real across: 0          // where this is on the screen
    property real down: 0
    property real base: down         // where the bar ends, or the edge of the screen when there is no bar
    property bool windows: false     // shows the windows behind, and not only the wallpaper

    readonly property var none: Qt.vector4d(0, 0, 0, -1)
    readonly property var piece0: pieces[0] ?? none
    readonly property var piece1: pieces[1] ?? none
    readonly property var piece2: pieces[2] ?? none
    readonly property size size: Qt.size(width, height)
    readonly property point origin: Qt.point(across, down - base)
    readonly property real density: Screen.devicePixelRatio
    readonly property real bezel: Theme.liquidBarBezel
    readonly property real depth: Theme.liquidDepth
    readonly property real frost: Theme.liquidBarFrost
    readonly property real fringe: Theme.liquidFringe
    readonly property real rim: Theme.liquidBarRim + (Theme.paperRim - Theme.liquidBarRim) * day
    readonly property real mirror: Theme.liquidBarMirror
    readonly property real around: Theme.liquidAround
    readonly property real blend: Theme.liquidBlend
    readonly property real cap: Theme.liquidCap
    readonly property real seen: paper.implicitWidth > 0 ? 1 : 0   // not its status: the last one stays while a new one loads
    readonly property real shown: Math.max(0, Math.min(1, arrive.value))
    Spring { id: arrive; target: glance.item?.ready ? 1 : 0 }
    readonly property color tint: BarTone.liquid
    readonly property real day: Ink.day       // the light mode, and how it looks
    readonly property color paperTone: Theme.paper
    readonly property real least: Theme.paperLeast
    readonly property real colour: Theme.paperColour
    readonly property real mist: Theme.paperBlur
    readonly property real crisp: Theme.paperEdge

    // The wallpaper as the screen crops it. Small, as the edge softens it, and one for all windows (Qt's cache).
    readonly property vector4d wall: {
        const w = Math.max(1, paper.implicitWidth), h = Math.max(1, paper.implicitHeight);
        const scale = Math.max(screen.width / w, screen.height / h);
        const x = 1 / (w * scale), y = 1 / (h * scale);
        return Qt.vector4d((1 - screen.width * x) / 2, (1 - screen.height * y) / 2 + base * y, x, y);
    }
    readonly property vector4d view: Qt.vector4d(0, base / screen.height, 1 / screen.width, 1 / screen.height)
    readonly property Item source: paper
    readonly property Item screenshot: glance.item
    Image {
        id: paper
        source: WallpaperFile.path === "" ? "" : "file://" + WallpaperFile.path.split("/").map(encodeURIComponent).join("/")
        sourceSize.width: 1280
        asynchronous: true
        retainWhileLoading: true
        mipmap: true
        visible: false
    }
    // The screen as it was when this showed: later there would be this in it.
    Loader {
        id: glance
        active: glass.windows
        sourceComponent: ShaderEffectSource {
            readonly property bool ready: view.hasContent
            visible: false
            sourceItem: view
            hideSource: true
            mipmap: true
            textureSize: Qt.size(1280, 1280 * glass.screen.height / glass.screen.width)
            ScreencopyView {
                id: view
                width: glass.screen.width
                height: glass.screen.height
                captureSource: glass.screen
                live: false
            }
        }
    }
    fragmentShader: Qt.resolvedUrl("../common/hang.frag.qsb")
}
