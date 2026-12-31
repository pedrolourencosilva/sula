import QtQuick
import qs.common
import qs.common.options

// The glass of the dock and the window switcher (common/liquid.frag): clear, with what is behind it sharp and live.
// With the liquid glass off (Options.liquid) it is a flat plate, with the thin line and no light in the edge.
Item {
    id: plate
    property bool upright: false           // a dock at the left or the right: as thick as it is wide
    readonly property real thickness: upright ? width : height
    property real radius: Math.min(Theme.dockRadius, thickness / 2)
    property real full: Theme.dockHeight   // the height at which the shadow is whole
    readonly property real unit: Math.min(1, thickness / full)

    property bool liquid: Options.liquid
    property color tint: BarTone.liquid    // the colour of the glass, and how solid it is
    property real shadow: Theme.liquidShadow
    property real names: 0                 // the height at the bottom with text on it, which is darker
    property real bend: 1                  // it takes form with its edge, more than by fading in
    // Options.dockOptic "clear": Apple's Clear, the wallpaper bent at the edge. Needs where it is on the screen,
    // and no window behind (`free`): there Hyprland blurs, and a picture of the windows would cut their letters.
    property var screen: null
    property point place: Qt.point(-1, -1)
    property bool free: false
    // "apple": Apple's dock, all of it from the pictures of what is behind, only as liquid glass. "dark", "light" and "tinted", the
    // other materials: the same under a light filter of black, white or the wallpaper's colour
    readonly property var wholes: ["apple", "dark", "light", "tinted"]
    readonly property string optic: wholes.includes(Options.dockOptic) && !liquid ? "stock" : Options.dockOptic
    readonly property bool whole: wholes.includes(look)   // it blurs by itself: nothing for Hyprland to do
    function stainOf(look) {
        return look === "dark" ? Qt.rgba(0, 0, 0, Theme.filterDark) : look === "light" ? Qt.rgba(1, 1, 1, Theme.filterLight)
            : look === "tinted" ? Qt.alpha(BarTone.stain(look), Theme.filterTinted) : "transparent";
    }
    readonly property bool clear: look === "clear"
    // Over windows, what is under it with no sula in it (Underneath), taken when the windows change: the strip it may
    // cover, fixed while it grows so nothing is taken again then
    // The solid materials' own Clear (same option): Apple's dark glass with no bend and no lit rim,
    // painted from what is behind: the wallpaper and the windows. Dark: under grey;
    // Wallpaper: under the wallpaper's colour.
    readonly property bool solidClear: look === "solid"
    readonly property int painted: paintOf(look)
    // Another material comes in over the one before on the spring, as in the menus (HangGlass), and only then: the glass also
    // gets its look when the wallpaper has been read, at each opening of the switcher, and that is not a change of material.
    readonly property string look: !needs || !pictured ? "" : optic !== "clear" ? optic : plate.liquid ? "clear" : "solid"
    property string lookFrom: ""
    property string lookLast: ""
    property string opticLast: ""   // the material `lookLast` is of
    readonly property real turn: Math.max(0, Math.min(1, turning.value))
    Spring { id: turning; target: 1 }
    onLookChanged: {
        const last = lookLast, changed = opticLast !== optic;
        lookLast = look;
        opticLast = optic;
        if (!changed || !visible) return;
        const back = turning.running && lookFrom === look;   // from where it was
        turning.value = back ? 1 - turning.value : 0;
        turning.velocity = back ? -turning.velocity : 0;
        lookFrom = last;
        turning.start();
    }
    Component.onCompleted: { lookLast = look; opticLast = optic; }
    // The pictures stay until the look that needs them is gone
    readonly property bool needs: optic === "clear" || wholes.includes(optic)
    property bool reads: needs
    function settle() { reads = needs || turn < 1; }
    onNeedsChanged: Qt.callLater(settle)
    onTurnChanged: if (turn === 1) Qt.callLater(settle)
    readonly property bool pictured: reads && screen !== null && (place.x !== -1 || place.y !== -1) && wallpaper.status === Image.Ready
    // As it will be: what waits to show it need not show it change. Without a wallpaper, or with one that cannot be read, there is nothing to wait for
    readonly property bool ready: opacity <= 0 || !reads || pictured || WallpaperFile.path === "" || wallpaper.status === Image.Error
    function paintOf(look) { return look === "light" ? 4 : wholes.includes(look) ? 3 : look !== "solid" ? 0 : BarTone.tinted ? 2 : 1; }
    property rect underPart: Qt.rect(place.x - 48, place.y - 48, width + 96, height + 96)
    // Another's picture of what is behind instead of one of its own, and the part of the screen it is of
    property Item lent: null
    property rect lentPart
    // And its wallpaper: each one that reads it for itself holds it in the GPU again
    property Item lentPaper: null
    readonly property alias paper: wallImage
    readonly property Item wallpaper: lentPaper ?? wallImage
    readonly property Item lending: under.item?.ready ? under.item.picture : null
    readonly property rect seenPart: lent !== null ? lentPart : underPart
    readonly property bool overWindows: pictured && (lent !== null || !free && (under.item?.ready ?? false))
    readonly property bool bends: clear
    // From the wallpaper to the windows' picture and back on the spring, not in one frame: until the
    // picture comes, and while a window leaves, the wallpaper. Both are read only while it moves.
    Spring { id: toWindows; target: plate.overWindows ? 1 : 0 }
    readonly property real overAmount: toWindows.value
    Loader {
        id: under
        active: plate.lent === null && plate.pictured && (!plate.free || toWindows.value > 0.001)
        sourceComponent: Underneath { screen: plate.screen; part: plate.underPart; wallpaper: wallImage; blurred: !plate.wholes.includes(plate.optic) }
    }
    // What moved inside a window since the last picture (a page scrolled) has no event: who shows the glass asks for a new one
    // Not at once: the dock also opens because the last window closed, and that one is still in the list here. Hyprland ends the shell
    // that asks for a picture of a window that is gone ("invalid object")
    function refresh() { Qt.callLater(retake); }
    function retake() { under.item?.again(); }
    // The part of the screen it can ever be over, when it is a small one (the dock): only that of the wallpaper is read, as sharp.
    // The whole of it, for each screen, was 32 MB in memory and more in the GPU. Where that is in the picture takes its shape,
    // which the small one of the menus tells; with none (not liquid) it is read whole.
    property var strip: null
    property var cutting: null   // { source, full, rect } asked for, in pixels of the wallpaper at the screen's width
    property var cutDrawn: null  // and the one that is there
    readonly property var cutWanted: {
        const small = GlassPaper.kept, s = strip, on = screen;
        if (s === null || on === null || small.status !== Image.Ready || small.source.toString() !== GlassPaper.source || small.implicitWidth < 1) return null;
        const w = on.width, h = Math.round(w * small.implicitHeight / small.implicitWidth), scale = Math.max(1, on.height / h);
        const left = (w - on.width / scale) / 2, top = (h - on.height / scale) / 2;
        const from = (at, most) => Math.max(0, Math.min(most, 32 * Math.floor(at / 32))), to = (at, most) => Math.max(0, Math.min(most, 32 * Math.ceil(at / 32)));
        const x = from(left + s.x / scale - 48, w), y = from(top + s.y / scale - 48, h);
        return { source: GlassPaper.source, full: Qt.size(w, h),
            rect: Qt.rect(x, y, to(left + (s.x + s.width) / scale + 48, w) - x, to(top + (s.y + s.height) / scale + 48, h) - y) };
    }
    // Another wallpaper: the last one stays until the new one is known
    onCutWantedChanged: if (cutWanted !== null && JSON.stringify(cutWanted) !== JSON.stringify(cutting)) cutting = cutWanted
    readonly property bool cuts: strip !== null && Options.liquid
    Image {
        id: wallImage
        visible: false
        // Nothing is read with no plate to draw (the dock's default): each screen's dock held the wallpaper at its
        // width, and took the windows under it again at every change of window. `under` waits for this one.
        source: plate.lentPaper === null && plate.opacity > 0 && plate.reads && plate.screen !== null && WallpaperFile.path !== ""
            ? plate.cuts ? plate.cutting?.source ?? "" : GlassPaper.source : ""
        sourceClipRect: plate.cuts && plate.cutting !== null ? plate.cutting.rect : undefined
        onStatusChanged: if (status === Image.Ready) plate.cutDrawn = plate.cuts ? plate.cutting : null
        sourceSize.width: plate.screen?.width ?? 1280   // sharp: what is behind the clear glass is not blurred
        mipmap: true   // the solid materials' Clear reads it blurred
        asynchronous: true
        retainWhileLoading: true
    }
    visible: opacity > 0 && thickness > 0

    Loader {
        id: liquid
        readonly property real pad: Math.ceil(Theme.liquidSpread * plate.unit)
        anchors.fill: parent
        anchors.margins: -pad
        active: plate.opacity > 0
        sourceComponent: ShaderEffect {
            readonly property real pad: liquid.pad
            readonly property size size: Qt.size(plate.width, plate.height)
            readonly property real radius: Math.min(plate.radius, plate.thickness / 2)
            readonly property real bezel: Math.max(1, Math.min(Theme.liquidBezel, plate.thickness * 0.42))
            readonly property bool tinted: plate.liquid && plate.screen !== null && Options.dockTint >= 0   // this tint has no white
            readonly property real rim: tinted ? 0 : plate.liquid ? Theme.liquidRim : Theme.liquidBarRim
            readonly property real dim: plate.liquid && plate.screen !== null && Options.dockTint >= 0 ? Options.dockTint : Theme.liquidDim
            readonly property real shadow: plate.shadow
            readonly property real glow: plate.liquid && !tinted ? Theme.liquidGlow : 0
            readonly property real white: plate.liquid && !tinted ? Theme.liquidWhite : 0
            readonly property real names: plate.names
            readonly property real ground: Theme.liquidNames
            readonly property real bend: Math.max(0, Math.min(1, plate.bend))
            readonly property real density: Screen.devicePixelRatio
            // The glass is the picture it paints; in Wallpaper, with transparency, a little of Hyprland's blurred wallpaper (xray) under it
            // shows, to be a little more see-through. Never under 0.45, the blur rule's ignore_alpha.
            // Black glass (Options.dockTint, how dark): its colour whole, as `tint` comes premultiplied.
            // Dark: black; Wallpaper: in the wallpaper's hue, light enough to show
            readonly property color hue: !(plate.liquid && plate.screen !== null && Options.dockTint >= 0) ? "transparent"
                : BarTone.tinted ? BarTone.tint(0.4) : Theme.dark
            // Over windows it is whole: Hyprland's blur under it shows only the wallpaper (xray), a ghost over a window.
            // Dark is whole everywhere: with that blur under it, it took the wallpaper's colour.
            readonly property real paintedAlpha: plate.painted === 1 ? 1 : Math.max(1 - 0.4 * BarTone.through, BarTone.least)
            readonly property color tint: plate.painted === 1 || plate.painted === 2 ? Qt.alpha(plate.tint, paintedAlpha + (1 - paintedAlpha) * behindOn) : plate.tint
            readonly property real clearOptic: plate.bends ? 1 : 0
            readonly property real painted: plate.painted
            readonly property color stain: plate.stainOf(plate.look)
            readonly property real turn: plate.turn
            readonly property real paintedFrom: plate.paintOf(plate.lookFrom)
            readonly property real clearFrom: plate.lookFrom === "clear" ? 1 : 0
            readonly property color stainFrom: plate.stainOf(plate.lookFrom)
            readonly property real behindOn: Math.max(0, Math.min(1, plate.overAmount))
            readonly property Item behind: plate.lent ?? under.item?.picture ?? plate.wallpaper
            readonly property vector4d behindMap: Qt.vector4d(-plate.seenPart.x / plate.seenPart.width, -plate.seenPart.y / plate.seenPart.height,
                                                              1 / plate.seenPart.width, 1 / plate.seenPart.height)
            readonly property real half_: Math.min(plate.width, plate.height) / 2
            readonly property point place: plate.place
            readonly property Item paper: plate.wallpaper
            readonly property vector4d wall: {
                const cut = plate.lentPaper === null ? plate.cutDrawn : null;
                const w = Math.max(1, cut?.full.width ?? plate.wallpaper.implicitWidth), h = Math.max(1, cut?.full.height ?? plate.wallpaper.implicitHeight);
                const sw = plate.screen?.width ?? 1, sh = plate.screen?.height ?? 1;
                const scale = Math.max(sw / w, sh / h), x = 1 / (w * scale), y = 1 / (h * scale);
                const left = (1 - sw * x) / 2, top = (1 - sh * y) / 2;
                if (!cut) return Qt.vector4d(left, top, x, y);
                const r = cut.rect;   // of the whole, from the part that was read
                return Qt.vector4d((left * w - r.x) / r.width, (top * h - r.y) / r.height, x * w / r.width, y * h / r.height);
            }
            fragmentShader: Qt.resolvedUrl(turn < 1 ? "../common/liquidturn.frag.qsb" : "../common/liquid.frag.qsb")
        }
    }
}
