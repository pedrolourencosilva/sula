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
    // The solid materials' own Clear (same option, Pedro 2026-12-21): what is behind painted into the plate, which stays
    // as opaque as the material. Dark: its shapes in the dark's tones (Ink); Wallpaper: its colours, very soft (Aurora).
    readonly property bool solidClear: !plate.liquid && Options.dockOptic === "clear" && screen !== null && place.x >= 0
                                       && wallImage.status === Image.Ready
    readonly property int painted: !solidClear ? 0 : BarTone.tinted ? 2 : 1
    property rect underPart: Qt.rect(place.x - 48, place.y - 48, width + 96, height + 96)
    readonly property bool overWindows: (clear || solidClear) && !free && (under.item?.ready ?? false)
    readonly property bool bends: clear
    // From the wallpaper to the windows' picture and back on the spring, not in one frame (Pedro, 2026-12-21): until the
    // picture comes, and while a window leaves, the wallpaper. Both are read only while it moves.
    Spring { id: toWindows; target: plate.overWindows ? 1 : 0 }
    readonly property real overAmount: toWindows.value
    Loader {
        id: under
        active: (plate.clear || plate.solidClear) && (!plate.free || toWindows.value > 0.001)
        sourceComponent: Underneath { screen: plate.screen; part: plate.underPart; wallpaper: wallImage }
    }
    Image {
        id: wallImage
        visible: false
        source: Options.dockOptic === "clear" && plate.screen !== null && WallpaperFile.path !== ""
            ? "file://" + WallpaperFile.path.split("/").map(encodeURIComponent).join("/") : ""
        sourceSize.width: plate.screen?.width ?? 1280   // sharp: what is behind the clear glass is not blurred
        mipmap: true   // Ink and Aurora read it softened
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
            readonly property real rim: plate.liquid ? Theme.liquidRim : Theme.liquidBarRim
            readonly property real dim: Theme.liquidDim
            readonly property real shadow: plate.shadow
            readonly property real glow: plate.liquid ? Theme.liquidGlow : 0
            readonly property real white: plate.liquid ? Theme.liquidWhite : 0
            readonly property real names: plate.names
            readonly property real ground: Theme.liquidNames
            readonly property real bend: Math.max(0, Math.min(1, plate.bend))
            readonly property real density: Screen.devicePixelRatio
            readonly property color tint: plate.tint
            readonly property real clearOptic: plate.bends ? 1 : 0
            readonly property real painted: plate.painted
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
