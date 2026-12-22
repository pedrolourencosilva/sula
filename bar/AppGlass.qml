import QtQuick
import qs.common

// The glass of the dock and the window switcher (common/liquid.frag): clear, with what is behind it sharp and live.
// With the liquid glass off (Options.liquid) it is a flat plate, with the thin line and no light in the edge.
Item {
    id: plate
    property real radius: Math.min(Theme.dockRadius, height / 2)
    property real full: Theme.dockHeight   // the height at which the shadow is whole
    readonly property real unit: Math.min(1, height / full)

    property bool liquid: Options.liquid
    property color tint: BarTone.liquid    // the colour of the glass, and how solid it is
    property real shadow: Theme.liquidShadow
    property real names: 0                 // the height at the bottom with text on it, which is darker
    property real bend: 1                  // it takes form with its edge, more than by fading in
    // Trial (Options.dockOptic "clear"): Apple's Clear, the wallpaper bent at the edge. Needs where it is on the screen,
    // and no window behind (`free`): there Hyprland blurs, and a picture of the windows would cut their letters.
    property var screen: null
    property point place: Qt.point(-1, -1)
    property bool free: false
    readonly property bool clear: plate.liquid && Options.dockOptic === "clear" && screen !== null && place.x >= 0
                                  && wallImage.status === Image.Ready
    // Over windows, what is under it with no sula in it (Underneath), taken when the windows change: the strip it may
    // cover, fixed while it grows so nothing is taken again then
    // The solid materials' own Clear (same option, Pedro 2026-12-21): Apple's dark glass with no bend and no lit rim,
    // painted from what is behind: the wallpaper, and the windows too since Pedro asked (2026-12-21). Dark: under grey;
    // Wallpaper: under the wallpaper's colour.
    readonly property bool solidClear: !plate.liquid && Options.dockOptic === "clear" && screen !== null && place.x >= 0
                                       && wallImage.status === Image.Ready
    // Trial (Options.dockOptic "light", Pedro 2026-12-21): Apple's light Regular, as the menus with liquidOptic "light"
    // Trial "dark" (Pedro 2026-12-21): the same model as light, dark, for white text
    readonly property bool pale: ["light", "dark", "tinted"].includes(Options.dockOptic) && screen !== null && place.x >= 0 && wallImage.status === Image.Ready
    readonly property int painted: pale ? (Options.dockOptic === "light" ? 3 : 4) : !solidClear ? 0 : BarTone.tinted ? 2 : 1
    property rect underPart: Qt.rect(place.x - 48, place.y - 48, width + 96, height + 96)
    readonly property bool overWindows: (clear || solidClear || pale) && !free && (under.item?.ready ?? false)
    readonly property bool bends: clear
    // From the wallpaper to the windows' picture and back on the spring, not in one frame (Pedro, 2026-12-21): until the
    // picture comes, and while a window leaves, the wallpaper. Both are read only while it moves.
    Spring { id: toWindows; target: plate.overWindows ? 1 : 0 }
    readonly property real overAmount: toWindows.value
    Loader {
        id: under
        active: (plate.clear || plate.solidClear || plate.pale) && (!plate.free || toWindows.value > 0.001)
        sourceComponent: Underneath { screen: plate.screen; part: plate.underPart; wallpaper: wallImage }
    }
    Image {
        id: wallImage
        visible: false
        // Nothing is read with no plate to draw (the dock's default): each screen's dock held the wallpaper at its
        // width, and took the windows under it again at every change of window (2026-12-22). `under` waits for this one.
        source: plate.opacity > 0 && ["clear", "light", "dark", "tinted"].includes(Options.dockOptic) && plate.screen !== null && WallpaperFile.path !== ""
            ? "file://" + WallpaperFile.path.split("/").map(encodeURIComponent).join("/") : ""
        sourceSize.width: plate.screen?.width ?? 1280   // sharp: what is behind the clear glass is not blurred
        mipmap: true   // the solid materials' Clear reads it blurred
        asynchronous: true
        retainWhileLoading: true
    }
    visible: opacity > 0 && height > 0

    Loader {
        id: liquid
        readonly property real pad: Math.ceil(Theme.liquidSpread * plate.unit)
        anchors.fill: parent
        anchors.margins: -pad
        active: plate.opacity > 0
        sourceComponent: ShaderEffect {
            readonly property real pad: liquid.pad
            readonly property size size: Qt.size(plate.width, plate.height)
            readonly property real radius: Math.min(plate.radius, plate.height / 2)
            readonly property real bezel: Math.max(1, Math.min(Theme.liquidBezel, plate.height * 0.42))
            readonly property bool tinted: plate.liquid && plate.screen !== null && Options.dockTint >= 0   // the trial tint has no white (Pedro)
            readonly property real rim: tinted ? 0 : plate.liquid ? Theme.liquidRim : Theme.liquidBarRim
            readonly property real dim: plate.liquid && plate.screen !== null && Options.dockTint >= 0 ? Options.dockTint : Theme.liquidDim   // trial tint
            readonly property real shadow: plate.shadow
            readonly property real glow: plate.liquid && !tinted ? Theme.liquidGlow : 0
            readonly property real white: plate.liquid && !tinted ? Theme.liquidWhite : 0
            readonly property real names: plate.names
            readonly property real ground: Theme.liquidNames
            readonly property real bend: Math.max(0, Math.min(1, plate.bend))
            readonly property real density: Screen.devicePixelRatio
            // The glass is the picture it paints; in Wallpaper, with transparency, a little of Hyprland's blurred wallpaper (xray) under it
            // shows (Pedro: "um bocado mais transparência"). Never under 0.45, the blur rule's ignore_alpha.
            // Trial black glass (Options.dockTint, how dark): its colour whole, as `tint` comes premultiplied.
            // Dark: black; Wallpaper: in the wallpaper's hue, light enough to show (Pedro)
            readonly property color hue: !(plate.liquid && plate.screen !== null && Options.dockTint >= 0) ? "transparent"
                : BarTone.tinted ? BarTone.tint(0.4) : Theme.dark
            // Over windows it is whole: Hyprland's blur under it shows only the wallpaper (xray), a ghost over a window.
            // Dark is whole everywhere: with that blur under it, it took the wallpaper's colour (Pedro, 2026-12-21).
            readonly property real paintedAlpha: plate.painted === 1 ? 1 : Math.max(1 - 0.4 * BarTone.through, BarTone.least)
            readonly property color tint: plate.painted > 0 ? Qt.alpha(plate.tint, paintedAlpha + (1 - paintedAlpha) * behindOn) : plate.tint
            readonly property real clearOptic: plate.bends ? 1 : 0
            readonly property real painted: plate.painted
            readonly property real lift: Options.lightLift
            readonly property color stain: Options.dockOptic === "tinted" && WallpaperTint.known ? BarTone.tint(Theme.tintLightness) : Qt.rgba(0, 0, 0, 1)   // "tinted": the dark glass goes to the wallpaper's colour
            readonly property real behindOn: Math.max(0, Math.min(1, plate.overAmount))
            readonly property Item behind: under.item?.picture ?? wallImage
            readonly property vector4d behindMap: Qt.vector4d(-plate.underPart.x / plate.underPart.width, -plate.underPart.y / plate.underPart.height,
                                                              1 / plate.underPart.width, 1 / plate.underPart.height)
            readonly property real half_: Math.min(plate.width, plate.height) / 2
            readonly property point place: plate.place
            readonly property Item paper: wallImage
            readonly property vector4d wall: {
                const w = Math.max(1, wallImage.implicitWidth), h = Math.max(1, wallImage.implicitHeight);
                const sw = plate.screen?.width ?? 1, sh = plate.screen?.height ?? 1;
                const scale = Math.max(sw / w, sh / h), x = 1 / (w * scale), y = 1 / (h * scale);
                return Qt.vector4d((1 - sw * x) / 2, (1 - sh * y) / 2, x, y);
            }
            fragmentShader: Qt.resolvedUrl("../common/liquid.frag.qsb")
        }
    }
}
