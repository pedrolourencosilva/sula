import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.options

// The box of everything small that pops up: the right click menus and the names in the dock.
// With the trial optic R4 (Options.liquidOptic) and where it is on the screen known (`screen`, `place`), it is Apple's
// dark Regular, as the right click menus: a picture of what is behind, taken as it shows, blurred and toned by thick.frag.
Rectangle {
    id: box
    property color tint: BarTone.popup
    property var screen: null
    property point place: Qt.point(-1, -1)   // its top left on the screen
    property int blurMax: 16   // of the picture behind, with the trial optic: about 6 px, as Apple's small pieces
    readonly property real optic: ({ regular4: 3, regular4soft: 4, light: 5, dark: 6, tinted: 7 })[Options.liquidOptic] ?? 0
    readonly property bool apple: Options.liquid && optic > 0 && screen !== null && place.x >= 0
    readonly property bool ready: !apple || (capture.item?.hasContent ?? false)   // the picture it draws with is here
    radius: 12
    color: Options.liquid ? "transparent" : tint
    border { width: Options.liquid ? 0 : 1; color: Theme.outline }
    Loader {
        anchors.fill: parent
        active: Options.liquid && !box.apple
        sourceComponent: AppGlass { radius: box.radius; tint: box.tint; shadow: 0 }   // its window ends with it
    }
    Loader {   // what is behind, as it was when this showed
        id: capture
        // Only while its window is on the screen: a hidden one is `visible` too, and the dock's names held a picture per monitor
        // from the start. Coming back from sleep, Quickshell 0.3.2 took it again with the monitor gone, and crashed (2026-12-22).
        active: box.apple && box.visible && (box.QsWindow.window?.visible ?? false)
        sourceComponent: Item {
            readonly property bool hasContent: view.hasContent
            readonly property alias soft: soft
            readonly property int margin: Math.max(24, box.blurMax * 1.5)   // for the blur
            ScreencopyView { id: view; width: box.screen.width; height: box.screen.height; captureSource: box.screen; live: false }
            ShaderEffectSource {
                id: crop
                sourceItem: view
                hideSource: true
                visible: false
                width: box.width + 2 * parent.margin
                height: box.height + 2 * parent.margin
                sourceRect: Qt.rect(box.place.x - parent.margin, box.place.y - parent.margin, width, height)
                textureSize: Qt.size(width, height)
            }
            MultiEffect {
                id: soft
                width: crop.width; height: crop.height
                source: crop
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1
                blurMax: box.blurMax
                visible: false
                layer.enabled: true
            }
        }
    }
    Loader {
        readonly property real pad: 8
        anchors.fill: parent
        anchors.margins: -pad
        active: box.apple && (capture.item?.hasContent ?? false)
        sourceComponent: ShaderEffect {
            readonly property real pad: parent.pad
            readonly property real radius: box.radius
            readonly property size size: Qt.size(box.width, box.height)
            readonly property point origin: Qt.point(capture.item.margin, capture.item.margin)
            readonly property size whole: Qt.size(box.width + 2 * capture.item.margin, box.height + 2 * capture.item.margin)
            readonly property real through: BarTone.through
            readonly property color tint: box.tint
            readonly property Item behind: capture.item.soft
            readonly property real optic: box.optic
            readonly property real cap: Theme.liquidCap
            readonly property real lift: Options.lightLift
            readonly property color stain: Options.liquidOptic === "tinted" && WallpaperTint.known ? BarTone.tint(Theme.tintLightness) : Qt.rgba(0, 0, 0, 1)   // "tinted": the dark glass goes to the wallpaper's colour
            fragmentShader: Qt.resolvedUrl("../common/thick.frag.qsb")
        }
    }
}
