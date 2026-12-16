pragma Singleton
import QtQuick
import Quickshell

// Everything that defines the look lives here: one colour, two weights, three intensities.
Singleton {
    readonly property int barHeight: 32
    readonly property color background: Qt.rgba(12/255, 16/255, 18/255, 0.38)
    readonly property color panel: Qt.rgba(20/255, 24/255, 27/255, 0.72)  // menus and tooltips
    readonly property color menuGlass: Qt.rgba(12/255, 16/255, 18/255, 0.78)   // bottom of a bar menu
    readonly property color menuPopup: Qt.rgba(72/255, 84/255, 98/255, 0.5)   // over a bar menu: a step lighter, not darker
    // The liquid glass, after Apple's: it lifts what is dark behind it, and dims what is light.
    // Clear in the middle: the edge, its light and the shadow are what tell it from a window.
    readonly property real liquidLift: 0.04    // how much of a light tone of the bar's colour, over the dark
    readonly property real liquidLight: 0.6    // the lightness of that tone
    readonly property real liquidDim: 0.4      // how much of the bar's colour, over the light
    readonly property real liquidGrowth: 1.6   // how much thicker a large piece gets, at most
    readonly property real liquidShadow: 0.7   // over something plain and mid; more over text, less over light
    readonly property real liquidSpread: 22    // how far its shadow goes
    readonly property real liquidFrost: 2      // how soft what is behind gets, in pixels
    readonly property real liquidBezel: 20     // the width of the round edge, where the light bends
    readonly property real liquidDepth: 2.4    // how thick it is, for that width: more bends more
    readonly property real liquidFringe: 0.05  // how far the colours part in the edge
    readonly property real liquidRim: 0.6      // the light on the edge
    readonly property real liquidGlow: 0.05    // the light that comes in through it, and fades to the middle
    readonly property real liquidMirror: 0.8   // how much of the colours around the glass it reflects
    readonly property int liquidAround: 40     // how far around it those are taken from
    // Of the bar and menus (Options.liquid), which have text on them
    readonly property real liquidBarBezel: 24   // the width of their round edge, which fades into the middle
    readonly property real liquidBarFrost: 6    // how soft what is behind gets in it: no letters to read
    readonly property real liquidBarRim: 0.12   // and the light on it
    readonly property real liquidBarMirror: 0.4 // and what it reflects: less than the dock's, or the middle looks dark beside it
    readonly property real liquidCap: 0.36      // the most light left behind the text: keeps the dimmed one readable
    readonly property int liquidBlend: 90       // how far down a menu the bar's wallpaper gives way to the windows
    // Their light mode (Options.light): what is behind gets lighter, and keeps its shapes and colours
    readonly property real paperLeast: 0.66     // how light the darkest gets: keeps dark text readable
    readonly property real paperColour: 0.6     // how much of the colours is kept
    readonly property real paperBlur: 0.6       // of the blur of the dark glass
    readonly property real paperEdge: 0.8       // how sharp its edge is, and the light gathered in it
    readonly property real paperRim: 0.4        // the line of light around it
    readonly property color paper: "#f4f6f7"    // when it is not see-through
    readonly property color paperText: Qt.rgba(12/255, 16/255, 18/255, 0.9)
    readonly property color paperDimmed: Qt.rgba(12/255, 16/255, 18/255, 0.74)
    readonly property color paperDisabled: Qt.rgba(12/255, 16/255, 18/255, 0.36)
    readonly property color paperHighlight: Qt.rgba(12/255, 16/255, 18/255, 0.1)
    readonly property color paperOutline: Qt.rgba(12/255, 16/255, 18/255, 0.12)
    readonly property color paperHairline: Qt.rgba(12/255, 16/255, 18/255, 0.07)
    readonly property color paperAlert: "#c62822"
    readonly property int liquidPatience: 120// the most it waits for the picture of what is behind, in ms
    readonly property int liquidChange: 350    // and while the workspace slides, with the edge not bending
    readonly property real dockTintSaturation: 1.3   // wallpaper saturation multiplier for bar colours
    readonly property int shelfHeight: 16
    readonly property int shelfRadius: 5
    readonly property real dockShadowStrength: 0.55  // under each icon, when the dock has no glass
    // Without transparency (Options.tone; BarTone gives them out): the bar and its menus, then what opens over them.
    readonly property color graphite: "#0c1012"
    readonly property color graphitePopup: "#1c2226"
    readonly property color slate: "#232a31"
    readonly property color slatePopup: "#343d46"
    readonly property real tintLightness: 0.11        // the wallpaper's hue, this dark,
    readonly property real tintPopupLightness: 0.19
    readonly property real tintSaturation: 0.4        // and at most this strong: it covers large areas
    readonly property real sharpAlpha: 0.94           // the least dense any glass gets without blur: the text behind must not read
    readonly property color hairline: Qt.rgba(1, 1, 1, 0.07)
    readonly property color outline: Qt.rgba(1, 1, 1, 0.12)

    readonly property color text: Qt.rgba(1, 1, 1, 0.92)
    readonly property color dimmed: Qt.rgba(1, 1, 1, Options.liquid ? 0.75 : 0.60)   // stronger on the liquid glass, which is lighter
    readonly property color disabled: Qt.rgba(1, 1, 1, 0.35)
    readonly property color inverse: "#0c1012"   // text on something white
    readonly property color highlight: Qt.rgba(1, 1, 1, 0.14)
    readonly property color alert: "#ff6961"

    // The system's font, through fontconfig (Pedro, 2026-12-15): kyma ships none of its own.
    readonly property string fontFamily: "sans-serif"
    // Text and symbol sizes. App icons use launcherIcon, dockIcon and switcherIcon.
    readonly property int fontSize: 13
    readonly property int largeFontSize: 16   // lyrics, the calendar's arrows
    readonly property int smallIconSize: 15
    readonly property int iconSize: 17
    readonly property int largeIconSize: 24   // previous and next
    readonly property int extraLargeIconSize: 30   // primary actions such as play/pause
    // Drawn smaller, in the same box, for a symbol much fuller than its neighbours: at least 1.4×
    // their filled area in the 24-unit grid (lan: 33 % against 16–23 %). The list is `Icons.dense`.
    readonly property int denseIconSize: smallIconSize
    readonly property int menuRadius: 16
    // The shadow of the menus. With the outline on top it has to stay under 0.35 (the
    // ignore_alpha of the blur rule), or Hyprland would blur it: a bright line.
    readonly property real shadowStrength: 0.27
    readonly property int shadowReach: 56
    readonly property int shadowDrop: 10
    readonly property int trayMenuWidth: 256   // longer text is cut
    readonly property int menuMaxHeight: 640
    readonly property int menuRowHeight: 28
    readonly property int menuIndent: iconSize + 10   // under the text of a line with an icon
    readonly property int tileHeight: 40
    readonly property int tileRadius: 10
    readonly property int menuListHeight: 210   // a long list scrolls; half a row hints at more
    readonly property int lyricsHeight: 132
    readonly property real lyricsLead: 0.15   // a line starts to light up this early, in seconds
    readonly property int levelWidth: 256   // the popup of the volume and brightness keys
    readonly property int levelHeight: 48
    readonly property int levelTime: 1500   // how long it stays, in ms
    readonly property int noticeWidth: 320   // the notifications that arrive
    readonly property int noticeGap: 16      // between them
    readonly property int noticeListHeight: 420   // the history, before it scrolls
    readonly property int noticeTime: 5000   // how long they stay, in ms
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
    readonly property int settingsWidth: 384   // the settings, down the left of the screen
    readonly property int settingsMargin: 20
    readonly property int settingsHero: 220    // the picture at the top of a page
    readonly property int settingsWindowWidth: 840   // or in a window of their own
    readonly property int settingsWindowHeight: 680  // all of Appearance, with no scrolling
    readonly property int settingsWindowMargin: 32
    readonly property int settingsWindowHero: 250
    readonly property int settingsSearch: 200        // the width of the field to search in
    readonly property int settingsFound: 1600        // how long what was searched for stays lit, in ms
    readonly property int settingsTile: 116    // the main menu: the height of a block
    readonly property int settingsTileGap: 12  // between blocks; their corners are menuRadius
    readonly property color settingsTileColor: Qt.rgba(1, 1, 1, 0.09)   // with no outline: the tone alone draws them
    readonly property int settingsRadius: 12   // of the pictures to choose: smaller than a block, so less round
    readonly property int settingsGap: 34      // between sections: the space alone tells them apart
    readonly property int settingsSwatch: 56   // the height of a colour to choose
    readonly property int settingsPicture: 78  // and of a picture
    readonly property int switcherCell: 88    // the window switcher: one card per window
    readonly property int switcherIcon: 52
    readonly property int switcherGap: 6      // between cards
    readonly property int switcherPadding: 12
    readonly property int switcherTitle: 52   // the room under the cards, for the name of the chosen one

    readonly property color overviewShade: Qt.rgba(menuGlass.r, menuGlass.g, menuGlass.b, 0.90)
    readonly property real overviewCoverage: 0.55   // target share of the available area covered by previews
    readonly property int overviewGap: 40       // between the workspaces there, and to the edges
    readonly property int overviewSpread: 12    // room around each window, so they read as loose

    readonly property real pressScale: 0.90   // held scale at largeIconSize
    readonly property real menuPressScale: 0.92
    readonly property real pressInkLimit: 1.2   // largest multiplier from the symbol's fill

    // Same spring as the windows in Hyprland: 0.4 s, almost no bounce.
    readonly property real springStiffness: 247
    readonly property real springDamping: 28
    // The shake of a wrong password, as people know it from everywhere: about three swings in half a
    // second, ~10 px (the only motion with another spring).
    readonly property real shakeStiffness: 1936
    readonly property real shakeDamping: 17
    readonly property real shakeSpeed: 620
    // The red that comes and goes with the shake (RefusedGlow), on the usual spring.
    readonly property real refusedTint: 0.4    // of `alert`, at its strongest
    readonly property real refusedSpeed: 40    // the push that takes it there, in about 70 ms
    readonly property int passwordDot: 6       // what a password shows, each growing in (PasswordInput)

    readonly property int normalWeight: Font.Medium      // 500
    readonly property int strongWeight: Font.DemiBold     // 600
}
