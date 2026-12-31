pragma Singleton
import QtQuick
import Quickshell
import qs.common.options

// Everything that defines the look lives here: one colour, two weights, three intensities.
Singleton {
    // Accessibility: text can be larger; what holds text grows with it, never smaller.
    readonly property real textScale: Accessibility.textScale
    readonly property real grow: Math.max(1, textScale)
    readonly property int barHeight: Math.round(32 * grow)
    readonly property color background: Qt.rgba(12/255, 16/255, 18/255, 0.38)
    readonly property real darkLeast: 0.72   // the least the Dark material covers, as Apple's dark glass
    readonly property color panel: Qt.rgba(20/255, 24/255, 27/255, 0.72)  // menus and tooltips
    readonly property color menuGlass: Qt.rgba(12/255, 16/255, 18/255, 0.78)   // bottom of a bar menu
    readonly property color menuPopup: Qt.rgba(72/255, 84/255, 98/255, 0.5)   // over a bar menu: a step lighter, not darker
    // The glass of the dock and the switcher: clear, with what is behind it sharp and live. Its edge,
    // the light in it and its shadow are what tell it from the rest.
    readonly property real liquidDim: 0.08     // how much of the bar's colour it has
    readonly property real liquidNames: 0.4    // and how much more under the names of the switcher
    readonly property real liquidShadow: 0.3
    readonly property real liquidSpread: 29    // how far its shadow goes
    readonly property real liquidBezel: 12     // the width of the round edge
    readonly property real liquidWhite: 0.04   // a trace of white over all of it
    readonly property real liquidRim: 0.7      // the light on the edge
    readonly property real liquidGlow: 0.03    // the light that comes in through it, and fades to the middle
    readonly property real liquidDay: 58/255   // the light it adds in Light, as Apple's dock in light mode: the switcher, with dark names on it
    readonly property real dockDay: 38/255     // and in the dock, which has no text: a little darker
    readonly property real switcherFilter: 0.35   // how much of black (Dark) or of the wallpaper's colour (Wallpaper) is over the switcher's glass
    readonly property int liquidAround: 40    // how far around a menu it takes the colours it reflects
    // Of the bar and menus (Options.liquid), which have text on them
    readonly property real liquidBarBezel: 24   // the width of their round edge, which fades into the middle
    readonly property real liquidBarDepth: 2.4
    readonly property real liquidBarFringe: 0.05
    readonly property real liquidFrostedMip: 5.3
    readonly property real liquidClearMip: 3.3
    readonly property real liquidFrostedSpread: 21
    readonly property real liquidClearSpread: 5
    readonly property real liquidBarFrost: 6    // how soft what is behind gets in it: no letters to read
    readonly property real liquidBarRim: 0.12   // and the light on it
    readonly property real liquidBarMirror: 0.4 // and what it reflects: less than the dock's, or the middle looks dark beside it
    readonly property real liquidCap: 0.36      // the most light left behind the text: keeps the dimmed one readable
    readonly property int liquidBlend: 90       // how far down a menu the bar's wallpaper gives way to the windows
    readonly property real dockTintSaturation: 1.3   // wallpaper saturation multiplier for bar colours
    readonly property int shelfHeight: 16
    readonly property int shelfRadius: 5
    readonly property real dockShadowStrength: 0.55  // under each icon, when the dock has no glass
    // Without transparency (Options.tone; BarTone gives them out): the bar and its menus, then what opens over them.
    readonly property color dark: "#0c1012"
    readonly property color darkPopup: "#1c2226"
    readonly property color paper: "#f4f6f7"        // Light without the glass (Reduce transparency)
    readonly property color paperPopup: "#ffffff"   // a step above it, as darkPopup above dark
    readonly property real tintLightness: 0.17        // the wallpaper's hue, this dark (0.11 reads as Dark),
    readonly property real tintPopupLightness: 0.25   // a step above tintLightness, as darkPopup above dark
    readonly property real tintSaturation: 0.6        // and at most this strong: it covers large areas
    readonly property real tintLeastSaturation: 0.35  // and at least this, so it never reads as Dark,
    readonly property real tintLift: 0.6              // how far its glass takes what is behind towards that colour
    readonly property real tintGrey: 0.05             // unless the wallpaper is grey: then it stays grey
    readonly property real sharpAlpha: 0.94           // the least dense any glass gets without blur: the text behind must not read
    // Increase contrast: the same white, stronger.
    readonly property bool strong: Accessibility.increaseContrast
    // Light (the Material, or Options.liquidOptic "light"): dark text
    readonly property bool lightGlass: Options.light || Options.liquid && Options.liquidOptic === "light"
    // From white to dark and back on the spring, with the glass under it
    Spring { id: inked; target: lightGlass ? 1 : 0 }
    // In the middle of the way, quicker than the glass: at the same pace both are the same grey there, with no text to read
    readonly property real inkTurn: Math.max(0, Math.min(1, (inked.value - 0.35) / 0.3))
    function ink(a, light, turn = inkTurn) {
        return Qt.rgba(1 + (12/255 - 1) * turn, 1 + (16/255 - 1) * turn, 1 + (18/255 - 1) * turn, a + (light - a) * turn);
    }
    readonly property color dimmedAtRest: ink(strong ? 0.92 : Options.liquid ? 0.75 : 0.60, strong ? 0.92 : 0.74, lightGlass ? 1 : 0)   // for what is worked out from it, once and not at each frame
    readonly property color hairline: ink(strong ? 0.18 : 0.07, strong ? 0.18 : 0.07)
    readonly property color outline: ink(strong ? 0.30 : 0.12, strong ? 0.30 : 0.12)

    readonly property color text: ink(strong ? 1 : 0.92, strong ? 1 : 0.9)
    readonly property color dimmed: ink(strong ? 0.92 : Options.liquid ? 0.75 : 0.60, strong ? 0.92 : 0.74)   // stronger on the liquid glass, which is lighter
    readonly property color disabled: ink(strong ? 0.68 : 0.35, strong ? 0.65 : 0.36)   // only of what cannot be used: what is to be read is dimmed at least
    readonly property color inverse: ink(1, 1, 1 - inkTurn)   // text on something the colour of the text
    readonly property color highlight: ink(0.14, strong ? 0.12 : 0.1)   // no lighter with Increase contrast: under white text that takes contrast away
    // What is selected or pointed at in a list or a menu (SelectionBox): a lighter fill inside a thin line, as the edge of the glass
    readonly property color selection: ink(0.07, 0.05)
    readonly property color selectionLine: ink(strong ? 0.45 : 0.18, strong ? 0.45 : 0.18)
    // What is on: switches, the tiles of the control centre, today. Only the Wallpaper material borrows the image hue for it.
    function settingsTinted() {
        return Options.materialOptic === "tinted" && !strong && WallpaperTint.known && WallpaperTint.saturation >= tintGrey;
    }
    function settingsAccent() {
        return settingsTinted() ? Qt.hsla(WallpaperTint.hue, 0.48, 0.87, 1) : text;
    }
    function settingsSelection(neutral) {
        return settingsTinted() ? Qt.alpha(settingsAccent(), 0.17) : neutral;
    }
    // Red text and symbols, readable on each material: dark on Light, lighter on the glass that gets lighter
    readonly property color alert: alertOn(inkTurn)
    readonly property color alertLight: Options.material === "dark" ? (strong ? "#ffa59e" : "#ff948d") : strong ? "#ffd0cb" : "#ffb4ad"
    readonly property color alertDark: "#a3000d"
    function alertOn(turn) {   // from 0, beside white text, to 1, beside dark text
        const a = alertLight, b = alertDark;
        return Qt.rgba(a.r + (b.r - a.r) * turn, a.g + (b.g - a.g) * turn, a.b + (b.b - a.b) * turn, 1);
    }
    readonly property color refused: "#ff6961"   // the glow in a field (RefusedGlow): nothing to read

    // The system's font, through fontconfig: sula ships none of its own.
    readonly property string fontFamily: FontOptions.family   // "sans-serif" unless one was chosen
    // Text and symbol sizes. App icons use launcherIcon, dockIcon and switcherIcon.
    readonly property int fontSize: Math.round(13 * textScale)
    readonly property int badgeFontSize: Math.round(11 * textScale)   // only a number inside a small shape: the workspaces of the bar
    readonly property int largeFontSize: Math.round(16 * textScale)   // lyrics, the calendar's arrows
    readonly property int pageFontSize: Math.round(20 * textScale)    // the name of a page of the settings
    readonly property int codeFontSize: Math.round(30 * textScale)   // only the codes to pair Bluetooth devices
    readonly property int smallIconSize: 15
    readonly property int iconSize: 17
    readonly property int largeIconSize: 24   // previous and next
    readonly property int extraLargeIconSize: 30   // primary actions such as play/pause
    // Drawn smaller, in the same box, for a symbol much fuller than its neighbours: at least 1.4×
    // their filled area in the 24-unit grid (lan: 33 % against 16–23 %). The list is `Icons.dense`.
    readonly property int denseIconSize: smallIconSize
    readonly property int menuRadius: 16
    // Elevation (after macOS): the higher a piece sits, the larger, softer and
    // lower its shadow. Each level is a wide shadow plus the same short one at the edge (contact).
    // With the outline on top, the two together have to stay under 0.35 (the ignore_alpha of
    // the blur rule), or Hyprland would blur them: a bright line.
    // High: settings, launcher, password prompt. Its reach and drop are also the room left for any shadow.
    readonly property real shadowStrength: 0.27
    readonly property int shadowReach: 56
    readonly property int shadowDrop: 10
    // Middle: the bar's menus, notifications, the volume and brightness popup.
    readonly property real menuShadowStrength: 0.24
    readonly property int menuShadowReach: 44
    readonly property int menuShadowDrop: 8
    // Low: right click menus.
    readonly property real smallShadowStrength: 0.2
    readonly property int smallShadowReach: 26
    readonly property int smallShadowDrop: 6
    // At every level.
    readonly property real contactShadowStrength: 0.1
    readonly property int contactShadowReach: 6
    readonly property int contactShadowDrop: 1
    readonly property int trayMenuWidth: 256   // longer text is cut
    readonly property int menuMaxHeight: 640
    readonly property int menuRowHeight: Math.round(28 * grow)
    readonly property int menuIndent: iconSize + 10   // under the text of a line with an icon
    readonly property int tileHeight: Math.round(40 * grow)
    readonly property int tileRadius: 10
    readonly property int controlTileHeight: Math.round(48 * grow)   // one square of the control centre
    readonly property int controlTileRadius: 11
    readonly property int controlBarHeight: Math.round(36 * grow)    // the bar with the power actions
    readonly property color controlBar: ink(strong ? 0.14 : 0.10, strong ? 0.12 : 0.08)
    readonly property int scrollLine: 3        // where a long list is (ScrollLine)
    readonly property int scrollLineHeld: 7    // under the pointer, to be dragged
    readonly property int scrollLineGap: 3     // from the side of the list
    readonly property int scrollLineLeast: 28  // the shortest, in a very long list
    readonly property int wheelStep: 120       // how far a list goes for each notch of a mouse wheel, as in browsers
    readonly property real wheelTime: 0.28     // s: how long it takes
    readonly property real scrollFriction: 3   // how fast a list slows down after the fingers leave the touchpad: a third of its speed is left after 0.37 s
    readonly property int scrollRecent: 80     // ms: how long before that counts for its speed
    readonly property int scrollLeast: 12      // pixels a second: slower than this, it stands still
    readonly property int scrollPull: 60       // how far fingers on a touchpad can pull a page past its end, ever harder
    readonly property int menuListHeight: 210   // a long list scrolls; half a row hints at more
    readonly property int lyricsHeight: 132
    readonly property real lyricsLead: 0.15   // a line starts to light up this early, in seconds
    readonly property int levelWidth: 256   // the popup of the volume and brightness keys
    readonly property int levelHeight: 48
    readonly property int levelTime: 1500   // how long it stays, in ms
    readonly property int noticeWidth: 320   // the notifications that arrive
    readonly property int noticeGap: 16      // between them
    readonly property int noticeListHeight: 420   // the history, before it scrolls
    // Screenshots
    readonly property int shotWidth: 248     // the small one that stays after a shot, at most; three quarters of it high
    readonly property var shotColors: ["#ff5a52", "#ffd23f", "#ffffff", "#14181b"]   // to draw on one: one of them shows on any image
    readonly property int shotStroke: 4      // what is drawn
    readonly property int shotText: 24       // and written on it
    readonly property int launcherWidth: 480
    readonly property int launcherField: 48   // where there is no bar to write in
    readonly property int launcherNudge: 10   // to the left of the middle: over a list on the left, the true middle looks off
    readonly property int launcherPulse: 700   // between the cursor coming and going, in ms
    readonly property int launcherRow: 40
    readonly property int launcherIcon: 24
    readonly property int launcherIndent: 8 + 8 + launcherIcon + 12   // where the text starts
    readonly property int launcherRows: 8   // at most in the clipboard history
    readonly property int launcherAppRows: 6   // in sight at once in the launcher, the rest scrolls
    readonly property int stripImage: 256   // the wallpaper picker: the width of its images
    readonly property real stripZoom: 1.4   // of the one in the middle
    readonly property int stripGap: 16
    readonly property int stripPadding: 20
    readonly property int stripName: 40     // the room under them, for the name
    readonly property int stripSmall: 640   // how wide the small images are kept
    readonly property int clipboardUnfolded: 240   // an entry of the clipboard history, before it scrolls
    readonly property int clipboardGap: 10   // between an unfolded entry and all of it, under it
    readonly property int dockHeight: 62
    readonly property int dockFloat: 8    // from the edge of the screen
    readonly property int dockRadius: 20
    readonly property int dockEdge: 12   // the room under the windows, where the marks are
    readonly property int dockIcon: 38
    readonly property int dockSlot: 52   // from one icon to the next
    readonly property int dockGap: 16    // between the pinned apps and the others
    readonly property int dockDivider: 28   // the height of the line in that gap
    readonly property int dockPadding: 8
    readonly property real dockZoom: 1.46   // of the icon under the pointer. With 1, it only rises by dockLift
    readonly property int dockReach: 130   // how far from the pointer the others grow too
    readonly property int dockLift: 4
    readonly property int dockMark: 16
    readonly property int dockMarkSlot: 26   // from one mark to the next, as a line
    readonly property int dockStarting: 8000   // most an app is shown opening, in ms, if no window comes
    readonly property real dockKnock: 5   // how fast a clicked icon shrinks before springing back
    readonly property int dockBreath: 90   // the mark of an app opening rests this long, in ms, before turning
    readonly property int authWidth: 360   // the password prompt of polkit
    readonly property int authHold: 700    // how long it stays after a right password, for the check, in ms
    readonly property int sectionGap: 16   // between sections of a menu
    readonly property int settingsMargin: 20
    readonly property int settingsWindowWidth: 840   // the settings in a window of their own
    readonly property int settingsWindowHeight: 680  // all of Appearance, with no scrolling
    readonly property int settingsSearch: 200        // the width of the field to search in
    readonly property int settingsFound: 1600        // how long what was searched for stays lit, in ms
    readonly property int settingsTileGap: 12  // between the blocks of a page; their corners are menuRadius
    readonly property color settingsTileColor: Qt.rgba(1, 1, 1, (strong ? 0.14 : 0.09) + ((strong ? 0.75 : 0.55) - (strong ? 0.14 : 0.09)) * inkTurn)   // with no outline: the tone alone draws them; whiter on the light glass
    readonly property int settingsRadius: 12   // of the pictures to choose: smaller than a block, so less round
    readonly property int settingsGap: 34      // between sections: the space alone tells them apart
    readonly property int settingsSwatch: 56   // the height of a colour to choose
    readonly property int settingsPicture: 78  // and of a picture
    // The settings' pages: the height
    readonly property int settingsChoice: 96      // of the drawn choices
    readonly property int settingsMaterial: 124   // and of the materials
    readonly property int settingsItem: 52        // of a line in a list that unfolds, and of a field
    readonly property int settingsButton: 28      // of a segmented button and a key
    readonly property int settingsButtonRadius: 8
    readonly property int settingsAction: 34      // of the button that stands out: Edit bar
    readonly property int settingsInset: 16       // what is inside a line or a block, from its sides
    readonly property int settingsLinePad: 10     // above and below what a line holds
    // The widgets on the desktop: plates on a grid, and the only text of other sizes
    readonly property int widgetCell: 164         // a small one; wide and large take two cells and the gap
    readonly property int widgetGap: 16           // between them, and inside; twice that to the edge of the screen
    readonly property int widgetSmallDigits: 26
    readonly property int widgetDigits: 46   // also the battery's level in the settings
    readonly property int widgetLargeDigits: 66
    readonly property int widgetExtraLargeDigits: 92
    // Right click menus
    readonly property int contextWidth: 224       // at least
    readonly property int contextRadius: 14
    readonly property int contextPadding: 6
    readonly property int contextRowRadius: 8
    readonly property int contextAppIcon: 18      // in the header
    readonly property int contextGap: 9           // where a separator goes
    // Edit desktop
    readonly property real editDesktop: 0.74      // the size of the desktop meanwhile, at most
    readonly property real editPile: 0.62         // and of the widgets to add, under it
    readonly property int editDoneWidth: 168
    readonly property int editDoneHeight: 44
    readonly property real editShade: 0.6         // over the screen, all but the bar
    readonly property color editPlate: Qt.alpha(darkPopup, 0.92)   // under a module lifted or hovered
    readonly property real editOutAlpha: 0.4      // of the menu's tone, in a module taken out

    readonly property int pickerSwatch: 88    // the width of the colour in the colour picker
    readonly property int switcherCell: 76    // the window switcher: one card per app
    readonly property int switcherTile: 72    // the height of the box of the chosen one
    readonly property int switcherIcon: 52
    readonly property int switcherGap: 6      // between cards
    readonly property int switcherPadding: 12
    readonly property int switcherName: 28    // the room under the cards, for the name of the chosen one
    readonly property int switcherDot: 5      // one for each window of an app with several, this far from the bottom of the box
    readonly property int previewWidth: 440   // at most, of the chosen window over the switcher; the others of its app half as large
    readonly property int previewHeight: 280
    readonly property int previewLeast: 90    // with less room than this over the switcher, none
    readonly property int previewFrame: 6
    readonly property int previewGap: 10      // between those of one app
    readonly property int previewWait: 15     // on a window before it is captured, in ms: with Tab held down, not all of them
    readonly property real previewShade: 0.45 // over the rest of the screen, with the chosen window at full size
    readonly property int switcherWait: 150   // Super held this long shows it, in ms: a quicker tap changes window with nothing drawn

    readonly property real pressScale: 0.90   // held scale at largeIconSize
    readonly property real menuPressScale: 0.92
    readonly property real pressInkLimit: 1.2   // largest multiplier from the symbol's fill

    // Same spring as the windows in Hyprland: 0.4 s, almost no bounce.
    // Reduce motion: quicker (about 0.1 s) and with no bounce; still interruptible. Only fades and
    // colours are left: what moves is at its place at once (`moves`, `still`, `grown` and `veil` in Spring).
    readonly property real springStiffness: Accessibility.reduceMotion ? 900 : 247
    readonly property real springDamping: Accessibility.reduceMotion ? 60 : 28
    // What the pointer lights, and the scroll that follows the keyboard: nine tenths there in about 50 ms, no bounce.
    readonly property real quickStiffness: 6000
    readonly property real quickDamping: 155
    // What opens (OpenSpring, MenuSpring), about 160 ms to nine tenths, and what closes, about 100. No bounce.
    readonly property real openStiffness: Accessibility.reduceMotion ? 900 : 625
    readonly property real openDamping: Accessibility.reduceMotion ? 60 : 50
    readonly property real closeStiffness: 1600
    readonly property real closeDamping: 80
    // A right click menu that goes (MenuReveal): the fade of the ones of macOS, half in 65 ms and nine tenths in 140.
    readonly property real fadeStiffness: 730
    readonly property real fadeDamping: 54
    // The line chosen in a menu blinks before it goes (Blink), in ms: its box off, then on
    readonly property int blinkOff: 70
    readonly property int blinkOn: 45
    readonly property real growFrom: 0.94   // the size a tooltip comes out from
    // The knob of a switch, on the usual stiffness: it goes 6 % too far, about 0.7 px, and comes back.
    readonly property real switchDamping: 21
    readonly property int switchStretch: 4     // and how much longer it gets on the way, or held
    // The shake of a wrong password, as people know it from everywhere: about three swings in half a
    // second, ~10 px.
    readonly property real shakeStiffness: 1936
    readonly property real shakeDamping: 17
    readonly property real shakeSpeed: Accessibility.reduceMotion ? 0 : 620   // with reduced motion only the red glow shows
    // The red that comes and goes with the shake (RefusedGlow), on the usual spring.
    readonly property real refusedTint: 0.4    // of `refused`, at its strongest
    readonly property real refusedSpeed: 40    // the push that takes it there, in about 70 ms
    readonly property int passwordDot: 6       // what a password shows (PasswordInput)

    readonly property int normalWeight: Font.Medium      // 500
    readonly property int strongWeight: Font.DemiBold     // 600
}
