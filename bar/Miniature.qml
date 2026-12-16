import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell.Widgets
import qs.common

// A small picture of the desktop, with the glass, the dock and the window switcher as chosen: it
// changes with them. What is on the desktop comes with the wallpaper, from the edges it belongs to,
// and goes back to them with `furnished`.
Item {
    id: mini
    property real lift: 0    // of the dock, for what is written under it
    property real inset: 0   // of the menu, for what is at its right
    property real start: 3 * unit   // of the bar's marks: further in where the corner is round
    property real wallpaperPixels: Theme.settingsWindowWidth * Screen.devicePixelRatio
    readonly property real barHeight: 5 * unit
    property real furnished: 1   // with 0, only the wallpaper
    readonly property alias arrived: photo.arrived
    readonly property real there: photo.arrived * furnished
    readonly property real unit: Math.min(width / 100, height / 56)

    component Line: Rectangle { color: Theme.text; height: 1.7 * mini.unit; radius: height / 2 }

    WallpaperPicture {
        id: photo
        anchors.fill: parent
        sourceSize.width: Math.ceil(mini.wallpaperPixels)
    }
    // The bar and a menu of it, in one piece as the real ones: the same glass, which starts as the
    // bar's and gets denser, the curves where they meet, and the wallpaper blurred behind.
    component Glass: ShapePath {
        strokeWidth: -1
        startX: 0; startY: 0
        PathLine { x: desktop.width; y: 0 }
        PathLine { x: desktop.width; y: mini.barHeight }
        PathLine { x: desktop.r + desktop.c; y: mini.barHeight }
        PathQuad { controlX: desktop.r; controlY: mini.barHeight; x: desktop.r; y: mini.barHeight + desktop.c }
        PathLine { x: desktop.r; y: desktop.b - desktop.c }
        PathQuad { controlX: desktop.r; controlY: desktop.b; x: desktop.r - desktop.c; y: desktop.b }
        PathLine { x: desktop.l + desktop.c; y: desktop.b }
        PathQuad { controlX: desktop.l; controlY: desktop.b; x: desktop.l; y: desktop.b - desktop.c }
        PathLine { x: desktop.l; y: mini.barHeight + desktop.c }
        PathQuad { controlX: desktop.l; controlY: mini.barHeight; x: desktop.l - desktop.c; y: mini.barHeight }
        PathLine { x: 0; y: mini.barHeight }
    }
    MultiEffect {
        anchors.fill: parent
        source: photo
        visible: desktop.visible && Options.blur
        opacity: photo.arrived
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1
        blurMax: 32
        maskEnabled: true
        maskSource: silhouette
    }
    Item {
        id: silhouette
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Shape {
            y: desktop.y
            width: parent.width
            height: parent.height
            preferredRendererType: Shape.CurveRenderer
            Glass { fillColor: "white" }
        }
    }
    Item {
        id: desktop
        readonly property real c: Math.min(3 * mini.unit, (b - mini.barHeight) / 2)
        readonly property real r: width - 6 * mini.unit - mini.inset
        readonly property real l: r - 26 * mini.unit
        readonly property real b: mini.barHeight + 28 * mini.unit * mini.there   // the menu comes out of the bar
        y: -mini.barHeight * (1 - mini.there)
        width: parent.width
        height: parent.height
        visible: mini.there > 0

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            Glass {
                fillGradient: LinearGradient {
                    x1: 0; y1: mini.barHeight; x2: 0; y2: Math.max(mini.barHeight + 1, desktop.b)
                    GradientStop { position: 0; color: BarTone.color }
                    GradientStop { position: 1; color: BarTone.menu }
                }
            }
            ShapePath {   // the line under both
                strokeWidth: 1
                strokeColor: Theme.hairline
                fillColor: "transparent"
                startX: 0; startY: mini.barHeight
                PathLine { x: desktop.l - desktop.c; y: mini.barHeight }
                PathQuad { controlX: desktop.l; controlY: mini.barHeight; x: desktop.l; y: mini.barHeight + desktop.c }
                PathLine { x: desktop.l; y: desktop.b - desktop.c }
                PathQuad { controlX: desktop.l; controlY: desktop.b; x: desktop.l + desktop.c; y: desktop.b }
                PathLine { x: desktop.r - desktop.c; y: desktop.b }
                PathQuad { controlX: desktop.r; controlY: desktop.b; x: desktop.r; y: desktop.b - desktop.c }
                PathLine { x: desktop.r; y: mini.barHeight + desktop.c }
                PathQuad { controlX: desktop.r; controlY: mini.barHeight; x: desktop.r + desktop.c; y: mini.barHeight }
                PathLine { x: desktop.width; y: mini.barHeight }
            }
        }
        Row {   // in the bar
            x: mini.start
            y: (mini.barHeight - height) / 2
            spacing: 1.5 * mini.unit
            Repeater {
                model: [7, 2, 12]
                Line { required property int modelData; width: modelData * mini.unit }
            }
        }
        Column {   // and in the menu
            x: desktop.l + 3 * mini.unit
            y: mini.barHeight + 4 * mini.unit
            spacing: 3 * mini.unit
            opacity: Math.max(0, 2 * mini.there - 1)
            Repeater {
                model: [18, 14, 20, 11]
                Line { required property int modelData; width: modelData * mini.unit }
            }
        }
    }
    MultiEffect {
        anchors.fill: parent
        source: photo
        visible: Options.blur && BarTone.through > 0 && mini.there > 0 && appSilhouette.hasGlass
        opacity: mini.there
        autoPaddingEnabled: false
        blurEnabled: true
        blur: Theme.settingsAppGlassBlur
        maskEnabled: true
        maskSource: appSilhouette
    }
    Item {
        id: appSilhouette
        readonly property bool hasGlass: switcherGlass.opacity > 0 || switcherShelf.opacity > 0
            || dockGlass.opacity > 0 || dockShelf.opacity > 0
        anchors.fill: parent
        visible: false
        layer.enabled: Options.blur && BarTone.through > 0 && mini.there > 0 && hasGlass

        Repeater {
            model: [switcherGlass, switcherShelf, dockGlass, dockShelf]
            Item {
                id: mask
                required property var modelData
                readonly property Item owner: modelData.parent
                x: owner.x
                y: owner.y
                width: owner.width
                height: owner.height
                scale: owner.scale
                opacity: Math.max(0, Math.min(1, modelData.opacity))

                Rectangle {
                    x: mask.modelData.x
                    y: mask.modelData.y
                    width: mask.modelData.width
                    height: mask.modelData.height
                    radius: mask.modelData.radius
                    color: "white"
                }
            }
        }
    }

    Item {   // the window switcher, open: the chosen one grows or, on glass, has a light under it
        id: switcher
        readonly property real cell: 10 * mini.unit
        readonly property real clear: Math.max(0, Math.min(1, 1 - plate.value))
        anchors.horizontalCenter: parent.horizontalCenter
        y: (mini.barHeight + parent.height - mini.lift - dock.height - height) / 2
        opacity: mini.there
        scale: 0.94 + 0.06 * mini.there   // as the real one
        width: 3 * cell + 4 * mini.unit
        height: cell + 6 * mini.unit
        AppGlass {
            id: switcherGlass
            anchors.fill: parent
            radius: 3 * mini.unit
            opacity: 1 - switcher.clear
        }
        Spring { id: plate; target: Options.switcher === "glass" ? 1 : 0 }
        Spring { id: shelf; target: Options.switcher === "shelf" ? 1 : 0 }
        AppShelf {
            id: switcherShelf
            width: parent.width
            height: switcher.cell * Theme.shelfHeight / Theme.switcherCell
            y: 1.5 * mini.unit + switcher.cell - height
            opacity: shelf.value
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1.5 * mini.unit
            width: switcher.cell
            height: width
            radius: 2 * mini.unit
            color: Theme.highlight
            opacity: 1 - switcher.clear
        }
        Repeater {
            model: Dock.keys.slice(0, 3)
            IconImage {
                required property string modelData
                required property int index
                x: 2 * mini.unit + index * switcher.cell + (switcher.cell - width) / 2
                y: 1.5 * mini.unit + (switcher.cell - height) / 2
                    + shelf.value * ((switcher.cell - height * scale) / 2 - switcher.cell * Theme.dockEdge / Theme.switcherCell)
                width: 7 * mini.unit
                height: width
                scale: index === 1 ? 1 + (Theme.dockZoom - 1) * switcher.clear : 1
                source: Dock.icon(modelData)
            }
        }
        Line {   // the switcher's name, with a dark edge like the real text
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 1.6 * mini.unit }
            width: 12 * mini.unit
            border { width: Math.max(1, Math.round(height / 4)); color: Theme.menuGlass }
        }
    }
    Item {   // the dock, with its own first apps
        id: dock
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: mini.lift - 10 * mini.unit * (1 - mini.there) }
        opacity: mini.there
        width: apps.width + 4 * mini.unit
        height: 10 * mini.unit
        AppGlass {
            id: dockGlass
            anchors.fill: parent
            radius: 3 * mini.unit
            opacity: Dock.plate
        }
        AppShelf {
            id: dockShelf
            anchors.bottom: parent.bottom
            width: parent.width
            height: parent.height * Theme.shelfHeight / Theme.dockHeight
            opacity: Dock.shelf
        }
        Row {
            id: apps
            anchors.centerIn: parent
            spacing: 2 * mini.unit
            Repeater {
                model: Dock.keys.slice(0, 5)
                IconImage {
                    required property string modelData
                    width: 7 * mini.unit
                    height: width
                    source: Dock.icon(modelData)
                }
            }
        }
    }
}
