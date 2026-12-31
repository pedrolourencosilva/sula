pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common.options

// The glass of the bar, its menus and what opens over them, as chosen in the settings: a colour
// (Options.tone) and how much shows through it (Options.transparency: 0 is solid, 1 the most that
// stays readable). The glass gets denser over a light wallpaper, so that dimmed text keeps 4.5:1
// against the brightest part behind the bar, and everywhere without blur. The wallpaper is
// read once, from a small decode of the edges of the image: nothing runs at rest.
Singleton {
    id: tone

    readonly property bool blurred: Options.blur
    readonly property real through: Math.max(0, Math.min(1, clear.value))
    Spring { id: clear; target: Math.max(0, Math.min(1, Options.transparency)) }

    readonly property color color: glass(base.now, bar.value)                   // the bar, and the menus where they meet it
    readonly property color menu: glass(base.now, Math.max(Theme.menuGlass.a, bar.value))   // the bottom of a menu
    readonly property color window: glass(base.now, Math.max(Theme.menuGlass.a, page.value))   // the settings, when a window: as a menu, or the tone would not show
    readonly property color panel: glass(mix(raised.now, shade.now, through), Math.max(Theme.panel.a, least))   // tooltips
    readonly property color popup: glass(mix(raised.now, light.now, through), Math.max(Theme.menuPopup.a, least))   // over a menu

    function glass(c, alpha) { return Qt.rgba(c.r, c.g, c.b, 1 - through * (1 - alpha)); }
    function lit(t) { return Qt.alpha(Theme.text, Theme.dimmed.a + (Theme.text.a - Theme.dimmed.a) * Math.max(0, Math.min(1, t))); }   // from dimmed to the text, under the pointer
    // The same for a colour that may be dimmed: under the pointer it is as strong as the text, or the box takes its contrast away.
    function raise(c, t) { return Qt.alpha(c, Math.max(c.a, c.a + (Theme.text.a - c.a) * Math.max(0, Math.min(1, t)))); }
    function between(a, b, t) { return t <= 0 ? a : t >= 1 ? b : Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t); }   // with how solid they are
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1); }

    // The colours: the base, what opens over it when solid and with glass, and the dark of the tooltips.
    readonly property bool tinted: Options.tone === "wallpaper" && !Options.liquidChosen && WallpaperTint.known   // Liquid has its own, dark
    // What the dark glass goes to, by its optic: black, or with "tinted" the wallpaper's colour.
    function stain(optic) { return optic === "tinted" && WallpaperTint.known ? tint(Theme.tintLightness) : Qt.rgba(0, 0, 0, 1); }
    function lift(optic) { return optic === "tinted" ? Theme.tintLift : Options.lightLift; }   // and how far
    function tint(lightness) {
        const found = Math.min(Theme.tintSaturation, WallpaperTint.saturation * Theme.dockTintSaturation);
        return Qt.hsla(WallpaperTint.hue, WallpaperTint.saturation < Theme.tintGrey ? found : Math.max(Theme.tintLeastSaturation, found), lightness, 1);
    }
    // The dock and the switcher: the colour of the bar, so that they go with it. With the liquid glass, clear;
    // without it, as a menu. `flows`: the menus of the bar show the windows behind them.
    readonly property bool flows: Options.liquid && through > 0
    readonly property real clarity: Math.max(0, Math.min(1, clarityMotion.value))
    Spring { id: clarityMotion; target: Options.usesGlassClarity ? Options.glassClarity : 0.5 }
    readonly property color liquid: Options.liquid ? Qt.rgba(base.now.r, base.now.g, base.now.b, 1 - through) : menu
    // The switcher has a glass for each Material (the dock has one for all): the same, under a filter in Dark and Wallpaper
    readonly property color switcherStain: Qt.alpha(stained.now, Math.max(0, Math.min(1, staining.value)))
    Tint { id: stained; to: tone.stain(tone.tinted ? "tinted" : "dark") }
    Spring { id: staining; target: Options.liquidChosen ? 0 : Theme.switcherFilter }
    // Light: one paper white, and pure white over it
    Tint { id: base; to: Options.light ? Theme.paper : tone.tinted ? tone.tint(Theme.tintLightness) : Theme.dark }
    Tint { id: raised; to: Options.light ? Theme.paperPopup : tone.tinted ? tone.tint(Theme.tintPopupLightness) : Theme.darkPopup }
    Tint { id: light; to: Options.light ? Theme.paperPopup : tone.tinted ? tone.tint(Theme.menuPopup.hslLightness) : Theme.menuPopup }
    Tint { id: shade; to: Options.light ? Theme.paper : tone.tinted ? base.to : Theme.panel }

    // While another Material comes in: what nobody sees waits for the end of it (WidgetWindow).
    readonly property bool turning: turn.running
    readonly property string material: Options.material
    onMaterialChanged: { turn.stop(); turn.velocity = 0; turn.value = 0; turn.start(); }
    Spring { id: turn; target: 1 }

    component Tint: Item {   // slides to a new colour
        property color to
        readonly property color now: Qt.rgba(red.value, green.value, blue.value, 1)
        Spring { id: red; target: to.r }
        Spring { id: green; target: to.g }
        Spring { id: blue; target: to.b }
    }

    function linear(c) { return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
    function luminance(r, g, b) { return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b); }
    // The ink of the floating bar: one for the whole bar, never a mix of colours.
    // Chosen by the average light of the wallpaper along the bar, as macOS does. But dark only where it can be read all along:
    // else white with a shadow, as light behind dark text looked like a glow.
    // From one to the other on the spring, as the text of the Material.
    readonly property color barInk: cells.length === 0 ? Theme.text : between(barInked.now, Theme.text, Place.plate)   // with its own glass, the text of the menus
    Tint { id: barInked; to: tone.barInkAtRest }
    readonly property color barInkAtRest: {
        const ink = inkOver(cells);
        return ink.hslLightness > 0.5 || cells.every(cell => contrast(ink, Theme.dimmedAtRest.a, cell) >= 4.5) ? ink : Theme.paperPopup;
    }
    function inkOver(cells) {   // white or dark, by the average light of these cells
        if (cells.length === 0) return Theme.paperPopup;
        const light = Theme.paperPopup, dark = Theme.dark;
        let under = 0.05;
        for (const cell of cells) under += luminance(...cell) / cells.length;
        const lightContrast = (luminance(light.r, light.g, light.b) + 0.05) / under;
        const darkContrast = under / (luminance(dark.r, dark.g, dark.b) + 0.05);
        return lightContrast >= darkContrast ? light : dark;
    }
    function part(side, from, to) {   // the cells of an edge of the wallpaper, from 0 to 1 along it
        const all = edges[side] ?? [];
        return all.slice(Math.max(0, Math.floor(from * all.length)), Math.max(1, Math.ceil(to * all.length)));
    }
    // The shadow behind the text of the floating bar: one ink cannot be readable all along a wallpaper with
    // light and dark parts. In each of the 16 parts as dense as its dimmed ink needs (barDimmed), so it may be nowhere.
    readonly property var shadeAtRest: Options.floatingBar || Place.plate < 1 ? cells.map(cell => shadeOver(cell)) : []
    property var shadeFrom: []
    property var shadeTo: []
    onShadeAtRestChanged: {   // from where it is, on the spring, with the ink
        shadeFrom = shadeAtRest.map((_, i) => shadeAt(i));
        shadeTo = shadeAtRest;
        shading.stop(); shading.velocity = 0; shading.value = 0; shading.start();
    }
    Spring { id: shading; target: 1 }
    function shadeAt(i) {
        const from = shadeFrom[i] ?? 0, to = shadeTo[i] ?? 0;
        return Math.max(0, Math.min(1, from + (to - from) * shading.value));
    }
    readonly property bool shaded: shadeTo.some(a => a > 0) || shading.running && shadeFrom.some(a => a > 0)
    readonly property matrix4x4 shade: {
        const n = Array.from({ length: 16 }, (_, i) => shadeAt(i));
        return Qt.matrix4x4(n[0], n[4], n[8], n[12], n[1], n[5], n[9], n[13], n[2], n[6], n[10], n[14], n[3], n[7], n[11], n[15]);   // by rows; the shader reads columns
    }
    // Where the wallpaper asks for it, the dimmed ink of the bar is nearly white: a stronger ink needs a fainter shadow.
    readonly property real liftedAlpha: Math.max(0.9, Theme.dimmedAtRest.a)
    Spring {
        id: lifted
        target: Options.floatingBar && tone.barInkAtRest.hslLightness > 0.5 && tone.cells.some(cell => tone.contrast(tone.barInkAtRest, Theme.dimmedAtRest.a, cell) < 4.5) ? 1 : 0
    }
    readonly property real barDimmed: Theme.dimmed.a + (liftedAlpha - Theme.dimmed.a) * Math.max(0, Math.min(1, lifted.value))
    function shadeOver(cell) {
        const ink = barInkAtRest, halo = Theme.dark;
        if (ink.hslLightness < 0.5) return 0;   // dark is chosen only where it needs none
        const over = [halo.r, halo.g, halo.b];
        return first(0, 0.02, a => contrast(ink, liftedAlpha, cell.map((c, i) => over[i] * a + c * (1 - a))) >= 4.5);
    }
    function contrast(ink, alpha, under) {
        const over = under.map((c, i) => [ink.r, ink.g, ink.b][i] * alpha + c * (1 - alpha));
        const a = luminance(...over) + 0.05, b = luminance(...under) + 0.05;
        return Math.max(a, b) / Math.min(a, b);
    }
    // The box under the pointer, on what has this ink: Theme.highlight is of the theme's, and is lost where the ink is the other.
    function hover(ink) { return Theme.ink(0.14, Theme.strong ? 0.12 : 0.1, 1 - ink.hslLightness); }
    function alert(ink) { return Theme.alertOn(1 - ink.hslLightness); }   // the red beside this ink
    // Under a module lifted or hovered while the bar is edited: the other tone of its ink, which may not be that of the material.
    function editPlate(ink) { return Qt.alpha(ink.hslLightness < 0.5 ? Theme.paperPopup : Theme.darkPopup, Theme.editPlate.a); }
    // The first of the steps from `from`, each `step` more, that is enough; 1 if none is. By halves: one by one, a new
    // Material held the shell for 40 ms at the click (measured).
    function first(from, step, enough) {
        let low = 0, high = Math.ceil((1 - from) / step - 0.001);
        while (low < high) {
            const middle = (low + high) >> 1;
            if (enough(from + middle * step)) high = middle;
            else low = middle + 1;
        }
        return Math.min(1, from + low * step);
    }
    // The least glass over `behind` (r, g, b, 0 to 1) that keeps Theme.dimmed readable.
    function needed(glass, behind) {
        const ink = Theme.dimmedAtRest, over = [glass.r, glass.g, glass.b];
        return first(Theme.background.a, 0.01, a => contrast(ink, ink.a, over.map((c, i) => c * a + behind[i] * (1 - a))) >= 4.5);   // white, or dark in Light
    }
    property var edges: ({})   // each edge of the wallpaper, in 16 cells
    readonly property var cells: edges[Place.bar] ?? []   // the one along the bar
    property var all: []     // and all of it
    property string measured: ""   // the wallpaper they are of
    // How light all of it is, from 0 to 100 as the eye sees it (CIE L*)
    readonly property real lightness: all.reduce((sum, cell) => {
        const y = luminance(...cell);
        return sum + (y > 0.008856 ? 116 * Math.cbrt(y) - 16 : 903.3 * y) / all.length;
    }, 0)
    readonly property real least: blurred ? 0 : Theme.sharpAlpha
    // Dark stays dark at the most transparency, as Apple's dark glass: not the wallpaper's colour
    readonly property real floor: Options.tone === "dark" && !Options.liquid ? Theme.darkLeast : Theme.background.a
    Spring { id: bar; target: Math.max(tone.floor, tone.least, ...tone.cells.map(c => tone.needed(base.to, c))) }
    Spring { id: page; target: Math.max(tone.floor, tone.least, ...tone.all.map(c => tone.needed(base.to, c))) }

    Process {
        id: sample
        property string of: ""
        // The image as the screens crop it (16:9): each edge, in 16 cells, then all of it, in 8 by 5.
        command: ["sh", "-c", `
            command -v magick >/dev/null || exit 0
            exec nice -n 15 magick -define jpeg:size=480x270 "$1" -resize 480x270^ -gravity center -extent 480x270 -write mpr:all +delete \\
                '(' mpr:all -gravity north -crop 100%x5%+0+0 +repage -scale '16x1!' ')' \\
                '(' mpr:all -gravity south -crop 100%x5%+0+0 +repage -scale '16x1!' ')' \\
                '(' mpr:all -gravity west -crop 3%x100%+0+0 +repage -scale '1x16!' ')' \\
                '(' mpr:all -gravity east -crop 3%x100%+0+0 +repage -scale '1x16!' ')' '(' mpr:all -scale '8x5!' ')' -depth 8 txt:-
        `, "sh", of]
        onExited: if (of !== tone.wallpaper) Qt.callLater(tone.look)   // changed meanwhile
        stdout: StdioCollector {
            onStreamFinished: {
                const cells = [], pixel = /#([0-9A-F]{2})([0-9A-F]{2})([0-9A-F]{2})/gi;   // grey images have one channel; the hex has three
                for (let m = pixel.exec(text); m; m = pixel.exec(text)) cells.push([1, 2, 3].map(i => parseInt(m[i], 16) / 255));   // no matchAll in this engine
                if (cells.length === 0) return;
                tone.held = { of: sample.of, cells: cells };
                tone.take();
            }
        }
    }
    readonly property string wallpaper: WallpaperFile.path
    function look() { if (wallpaper !== "" && !sample.running) { sample.of = wallpaper; sample.running = true; } }
    onWallpaperChanged: {
        if (measured !== "") { fading = true; late.restart(); }   // not at the start
        look();
    }

    // What follows from it, Light and Dark too (Automatic), waits until the new wallpaper has faded in and then turns on the
    // springs: together, the widgets drew at each frame of the fade, and each time Hyprland blurred the
    // screen again. The process that draws the wallpaper says when (DesktopMenu has the socket).
    property bool fading: false
    property var held: null   // measured, and not in use yet
    function settled(path) { if (path === wallpaper) rest(); }
    function rest() { late.stop(); fading = false; take(); }
    function take() {
        if (fading || !held) return;
        const found = held;
        held = null;
        if (found.of !== wallpaper) return;   // another is being measured
        const strip = n => found.cells.slice(16 * n, 16 * n + 16);
        edges = { top: strip(0), bottom: strip(1), left: strip(2), right: strip(3) };
        all = found.cells.slice(64);
        measured = found.of;
    }
    Timer { id: late; interval: 4000; onTriggered: tone.rest() }   // nobody said it: a screen that is off, or no such process
    Component.onCompleted: look()
}
