import QtQuick
import Quickshell.Wayland
import qs.common
import qs.common.options

// The liquid glass of the bar and of what hangs from it (common/hang.frag).
ShaderEffect {
    id: glass
    required property var screen
    property string side: Place.bar  // all that follows is along the bar and away from it: see Place
    property var pieces: []          // what hangs: Qt.vector4d(left, right, bottom, corner), from the left of the screen
    property real across: 0          // where this is on the screen
    property real down: 0
    property real base: down         // where the bar ends, or the edge of the screen when there is no bar
    property bool detached: false
    property real apart: detached ? 1 : 0    // on the way from one to the other: see Place
    readonly property real alone: detached ? 1 : 0
    readonly property real separate: detached ? Place.clearAt(apart) : 0
    readonly property real leave: detached ? 0 : Place.clearAt(apart)
    readonly property real joint: Place.jointAt(apart)
    property real rise: 0
    property bool windows: false     // shows the windows behind, and not only the wallpaper
    property real diffuseBevel: 0
    // The optic (common/hang.frag), by name: "stock" the plain liquid glass, "regular", "clear", "regular4", "regular4soft", "light" or "dark" (Options.liquidOptic)
    property string opticName: Options.liquidOptic
    property real extent: 0          // how large the piece is: its width, or the height of a control
    readonly property real optic: ({ regular: 1, clear: 2, regular4: 3, regular4soft: 4, light: 5, dark: 6, tinted: 7 })[opticName] ?? 0
    // Another material comes in over the one before on the spring, as the text changes its colour with it.
    // Both are drawn only meanwhile. Back to the one before half way: from where it was.
    property real opticFrom: 0
    property real opticLast: -1
    readonly property real turn: Math.max(0, Math.min(1, turning.value))
    Spring { id: turning; target: 1 }
    onOpticChanged: {
        const last = opticLast;
        opticLast = optic;
        if (last < 0 || last === optic) return;   // the first one
        const back = turning.running && opticFrom === optic;
        turning.value = back ? 1 - turning.value : 0;
        turning.velocity = back ? -turning.velocity : 0;
        opticFrom = last;
        turning.start();
    }
    Component.onCompleted: { opticLast = optic; follow(); }
    readonly property real thick: Math.max(0, Math.min(1, (extent - 48) / (840 - 48)))   // 0 a control or the bar, 1 the settings panel
    readonly property real half_: extent / 2
    readonly property real softLod: 9   // pixels: the settings panel scatters about 12 px, a menu about 9
    property string wallpaper: GlassPaper.source   // the picture of it
    // Another wallpaper comes in over the one before as it does on the desktop (GlassPaper), which is read only meanwhile.
    property string drawn: ""
    property string drawnBefore: ""
    readonly property bool changing: drawnBefore !== "" && GlassPaper.come < 1
    readonly property real come: changing ? GlassPaper.come : 1
    readonly property Item before: changing ? under.item : null
    readonly property vector4d wallBefore: wallOf(changing ? under.item : null)
    function follow() {
        if (drawn === wallpaper || GlassPaper.held && drawn !== "") return;
        if (GlassPaper.motion.running && drawn !== "") drawnBefore = drawn;
        drawn = wallpaper;
    }
    onWallpaperChanged: Qt.callLater(follow)
    Connections {
        target: GlassPaper
        function onTurned() { glass.follow(); }
        function onComeChanged() { if (GlassPaper.come === 1) glass.drawnBefore = ""; }
    }
    Loader {
        id: under
        active: glass.drawnBefore !== ""
        sourceComponent: Image { source: glass.drawnBefore; sourceSize.width: GlassPaper.width; mipmap: true; visible: false }   // still in Qt's cache
    }
    property bool waits: false       // something that is about to leave is still on the screen: no picture of it yet
    property bool keeps: false       // holds the picture of the screen, for the windows to come back to

    readonly property var none: Qt.vector4d(0, 0, 0, -1)
    readonly property var piece0: pieces[0] ?? none
    readonly property var piece1: pieces[1] ?? none
    readonly property var piece2: pieces[2] ?? none
    // Detached, the plates it is cut into: Qt.vector4d(left, right, top, bottom), as the pieces
    property var plates: []
    readonly property real slabs: plates.length
    readonly property var slab0: plates[0] ?? none
    readonly property var slab1: plates[1] ?? none
    readonly property var slab2: plates[2] ?? none
    readonly property var slab3: plates[3] ?? none
    readonly property var slab4: plates[4] ?? none
    readonly property var slab5: plates[5] ?? none
    readonly property size size: Qt.size(width, height)
    readonly property point origin: Qt.point(across, down - base)
    readonly property real turned: Place.isUpright(side) ? 1 : 0
    readonly property vector2d lamp: Place.direction(side, -0.6, -0.8)
    readonly property real density: Screen.devicePixelRatio
    readonly property real bezel: Theme.liquidBarBezel
    readonly property real depth: Theme.liquidBarDepth
    readonly property real frost: Theme.liquidBarFrost
    readonly property real faceMip: Theme.liquidFrostedMip + BarTone.clarity * (Theme.liquidClearMip - Theme.liquidFrostedMip)
    readonly property real faceSpread: Theme.liquidFrostedSpread + BarTone.clarity * (Theme.liquidClearSpread - Theme.liquidFrostedSpread)
    readonly property real clarityActive: Options.usesGlassClarity && optic < 4.5 || turn < 1 && opticFrom < 4.5 ? 1 : 0   // the shader leaves out the optics without it
    readonly property real fringe: Theme.liquidBarFringe
    readonly property real rim: Theme.liquidBarRim
    readonly property real mirror: Theme.liquidBarMirror
    readonly property real around: Theme.liquidAround
    readonly property real blend: Theme.liquidBlend
    readonly property real cap: Theme.liquidCap
    readonly property real lift: lifting.value
    Spring { id: lifting; target: BarTone.lift(glass.opticName) }   // with the stain, from one Material to another
    readonly property color stain: staining.now
    BarTone.Tint { id: staining; to: BarTone.stain(glass.opticName) }
    readonly property real loaded: paper.implicitWidth > 0 ? 1 : 0   // not its status: the last one stays while a new one loads
    // Detached: the wallpaper comes in over the fallback on the spring, with no jump. Connected keeps it as it was.
    Spring { id: reveal; target: glass.loaded }
    readonly property real seen: detached ? Math.max(0, Math.min(1, reveal.value)) : loaded
    readonly property real shown: Math.max(0, Math.min(1, arrive.value))
    Spring {
        id: arrive
        target: glass.windows && glance.item?.ready ? 1 : 0
        onTargetChanged: if ((glass.pieces[0]?.z ?? 1) <= 0) snap()   // before the glass has any height there is nothing to blend
    }
    readonly property color tint: BarTone.liquid
    // What a detached piece shows until the wallpaper's picture comes (or for good, with no wallpaper): the selected optic's
    // own backdrop, so Dark, Wallpaper and Light keep their look from the first frame instead of passing through Liquid's
    readonly property color fallbackBackdrop: opticName === "light" ? Theme.paper
        : opticName === "tinted" && WallpaperTint.known ? BarTone.tint(Theme.tintLightness) : Theme.darkPopup

    // The wallpaper as the screen crops it. Small, as the edge softens it, and one for all windows (Qt's cache).
    readonly property vector4d wall: wallOf(paper)
    function wallOf(image, side = glass.side, base = glass.base) {
        const w = Math.max(1, image?.implicitWidth ?? 1), h = Math.max(1, image?.implicitHeight ?? 1);
        const scale = Math.max(screen.width / w, screen.height / h);
        const x = 1 / (w * scale), y = 1 / (h * scale);
        return Place.picture(side, 0, base, screen.width, screen.height,
            Qt.point((1 - screen.width * x) / 2, (1 - screen.height * y) / 2), Qt.point(x, y));
    }
    readonly property vector4d view: Place.picture(side, 0, base, screen.width, screen.height, Qt.point(0, 0), Qt.point(1 / screen.width, 1 / screen.height))
    // The pictures it draws with are here, or will not come
    readonly property bool settled: !waits && paper.status !== Image.Loading && (!windows || (glance.item?.ready ?? false))
    readonly property Item source: paper
    readonly property Item screenshot: glance.item
    Image {
        id: paper
        source: glass.drawn
        sourceSize.width: GlassPaper.width
        asynchronous: true
        retainWhileLoading: true
        mipmap: true
        visible: false
    }
    // The screen as it was when this showed: later there would be this in it.
    Loader {
        id: glance
        active: !glass.waits && (glass.windows || glass.keeps)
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
    // For the optics, the picture of the screen blurred once (Softened), as it comes.
    readonly property Item softScreenshot: softGlance.item
    Loader {
        id: softGlance
        active: glass.optic > 0 && (!glass.clarityActive || glass.turn < 1) && (glance.item?.ready ?? false)
        sourceComponent: Softened {
            picture: glance.item
            across: glance.item.textureSize.width
            tall: glance.item.textureSize.height
            span: glass.screen.width
        }
    }
    fragmentShader: Qt.resolvedUrl(turn < 1 || changing ? "../common/hangturn.frag.qsb" : "../common/hang.frag.qsb")
}
