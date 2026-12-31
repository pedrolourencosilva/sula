import QtQuick
import QtQuick.Shapes
import qs.common
import qs.common.options

// The glass that hangs from the bar, with its outline. The item touches the bar (Place): here left, right and down are
// along the bar and away from it, as if it were on top.
Item {
    id: root
    property string side: Place.bar
    property real l: 0   // left edge
    property real r: 0   // right edge
    property real b: 0   // bottom edge
    property real c: 0   // radius of the corners
    property var screen: null
    property real across: 0          // where it is on the screen
    property real down: Theme.barHeight
    property bool detached: false
    property real apart: detached ? 1 : 0   // on the way from one to the other: see Place
    readonly property real clear: Place.clearAt(apart)
    readonly property real flare: c * Place.jointAt(apart)
    readonly property real rise: detached ? Place.riseAt(apart, c) : 0
    property real offset: Theme.contextPadding * clear
    property var plates: []   // detached, what it is cut into: Qt.rect(along, away, length, depth) from its corner
    property real fade: b   // how far down it reaches its full density
    // For a menu where the material is chosen: the picture of the screen is taken as it opens and
    // kept. Taken on coming back to liquid, it would have this menu in it.
    property bool keepsPicture: false
    property bool waits: false   // for the notifications to be out of that picture (NoticePopup.clears)
    property bool diffuseBevel: false
    property string optic: Options.liquidOptic   // see HangGlass
    property real extent: r - l                  // stays as it opens: the width
    // How high it sits, by its shadow (Theme): high for settings, the launcher and the password prompt.
    property bool high: false
    property bool low: false                   // as low as a right click menu: the widgets
    property bool windows: BarTone.flows       // shows the windows behind
    property string wallpaper: WallpaperFile.path   // of its screen, when that may have its own

    // Drawn by the CPU (the password prompt) there are no shaders: a flat plate, with Hyprland's blur behind
    readonly property bool fluid: Options.liquid && GraphicsInfo.api !== GraphicsInfo.Software

    readonly property HangGlass pane: fluid ? liquid.item : null   // for what is drawn with the same pictures (Tile)
    readonly property bool settled: !fluid || (liquid.item?.settled ?? true)   // see GlassReady

    visible: b > 0   // with no height, its outline would still be a line

    Turned {
        id: canvas
        side: root.side

        ShaderEffect {
            readonly property real around: reach + drop
            x: root.l - around
            y: 0
            width: root.r - root.l + 2 * around
            height: root.offset + root.b + around
            readonly property real topRoom: root.detached ? root.offset + root.rise : 0
            readonly property real separate: root.detached ? 1 : 0
            visible: root.b > 0
            // Goes with the last of the glass, while the corners shrink: whole, it would vanish in one frame.
            readonly property real going: Math.min(1, root.b / (2 * Theme.menuRadius))
            property real strength: (root.high ? Theme.shadowStrength : root.low ? Theme.smallShadowStrength : Theme.menuShadowStrength) * going
            property real reach: root.high ? Theme.shadowReach : root.low ? Theme.smallShadowReach : Theme.menuShadowReach
            property real drop: root.high ? Theme.shadowDrop : root.low ? Theme.smallShadowDrop : Theme.menuShadowDrop
            property real contact: Theme.contactShadowStrength * going
            property real contactReach: Theme.contactShadowReach
            property real contactDrop: Theme.contactShadowDrop
            property real radius: root.c   // a circle, just inside the curve of the glass: no gap
            property size size: Qt.size(width, height)
            property size glass: Qt.size(root.r - root.l, root.detached ? root.b - root.rise : root.b)
            // With the liquid glass it goes by what is behind, in the picture the glass has of it.
            readonly property Item source: root.fluid ? liquid.item?.screenshot ?? null : null
            readonly property real follows: source ? liquid.item.shown : 0
            readonly property vector4d view: root.screen === null ? Qt.vector4d(0, 0, 0, 0)
                : Place.picture(root.side, root.across + x, root.down + y, root.screen.width, root.screen.height, Qt.point(0, 0), Qt.point(1 / root.screen.width, 1 / root.screen.height))
            readonly property real turned: Place.isUpright(root.side) ? 1 : 0
            readonly property real slabs: root.plates.length
            readonly property var none: Qt.vector4d(0, 0, 0, 0)
            function cut(i) { const p = root.plates[i], w = (root.r - root.l) / 2; return p ? Qt.vector4d(p.x - w, p.x + p.width - w, p.y, p.y + p.height) : none; }
            readonly property vector4d slab0: cut(0)
            readonly property vector4d slab1: cut(1)
            readonly property vector4d slab2: cut(2)
            readonly property vector4d slab3: cut(3)
            readonly property vector4d slab4: cut(4)
            readonly property vector4d slab5: cut(5)
            readonly property vector2d fall: Place.direction(root.side, 0, 1)
            vertexShader: Qt.resolvedUrl("../common/shadow.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../common/shadow.frag.qsb")
        }

        Loader {
            id: liquid   // only as large as the glass: the window may be as wide as the screen
            x: root.l - root.c
            y: root.clear < 1 ? 0 : root.offset   // on its way out from under the bar, from there
            width: root.r - root.l + 2 * root.c
            height: Math.min(canvas.height - y, root.offset - y + root.b + 1)
            active: (root.fluid || root.keepsPicture) && root.screen !== null
            visible: root.fluid
            sourceComponent: HangGlass {
                side: root.side
                screen: root.screen
                windows: root.windows
                wallpaper: GlassPaper.address(root.wallpaper)
                keeps: root.keepsPicture
                waits: root.waits
                diffuseBevel: root.diffuseBevel ? 1 : 0
                opticName: root.optic
                extent: root.extent
                across: root.across + root.l - root.c
                down: root.down + liquid.y
                base: root.down + root.offset
                detached: root.detached
                apart: root.apart
                rise: root.rise
                plates: root.detached ? root.plates.map(p => Qt.vector4d(root.across + root.l + p.x, root.across + root.l + p.x + p.width, p.y, p.y + p.height)) : []
                pieces: [Qt.vector4d(root.across + root.l, root.across + root.r, root.b, root.c)]
            }
        }
        Shape {
            visible: !root.fluid && !root.detached
            anchors.fill: parent
            // Hard edges on purpose: Hyprland's blur is all or nothing per pixel, so a
            // soft edge would leave bright dots along the corners. The outline hides it.
            preferredRendererType: Shape.GeometryRenderer

            ShapePath {   // starts as the bar's glass, gets denser so text stays readable
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 0; y2: Math.max(1, root.fade)
                    GradientStop { position: 0; color: BarTone.color }
                    GradientStop { position: 1; color: BarTone.menu }
                }
                startX: root.l - root.flare; startY: 0
                PathQuad { controlX: root.l; controlY: 0; x: root.l; y: root.flare }
                PathLine { x: root.l; y: root.b - root.c }
                PathQuad { controlX: root.l; controlY: root.b; x: root.l + root.c; y: root.b }
                PathLine { x: root.r - root.c; y: root.b }
                PathQuad { controlX: root.r; controlY: root.b; x: root.r; y: root.b - root.c }
                PathLine { x: root.r; y: root.flare }
                PathQuad { controlX: root.r; controlY: 0; x: root.r + root.flare; y: 0 }
            }
        }

        Shape {
            visible: !root.fluid && !root.detached
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {   // the outline continues the bar's bottom line
                strokeWidth: 1
                strokeColor: Theme.hairline
                fillColor: "transparent"
                startX: root.l - root.flare; startY: -0.5
                PathQuad { controlX: root.l; controlY: -0.5; x: root.l; y: root.flare }
                PathLine { x: root.l; y: root.b - root.c }
                PathQuad { controlX: root.l; controlY: root.b; x: root.l + root.c; y: root.b }
                PathLine { x: root.r - root.c; y: root.b }
                PathQuad { controlX: root.r; controlY: root.b; x: root.r; y: root.b - root.c }
                PathLine { x: root.r; y: root.flare }
                PathQuad { controlX: root.r; controlY: -0.5; x: root.r + root.flare; y: -0.5 }
            }
        }
        Item {
            visible: root.detached && !root.fluid
            anchors.fill: parent
            clip: root.clear < 1   // what is still under the bar
            Repeater {
                model: root.plates.length
                Rectangle {
                    required property int index
                    readonly property rect plate: root.plates[index] ?? Qt.rect(0, 0, 0, 0)
                    x: root.l + plate.x
                    y: root.offset + root.rise + plate.y
                    width: plate.width
                    height: Math.max(0, Math.min(plate.height, root.b - root.rise - plate.y))
                    visible: height > 0
                    radius: Math.min(root.c, height / 2)
                    color: BarTone.menu
                    border.color: Theme.hairline
                }
            }
            Rectangle {
                visible: root.plates.length === 0
                x: root.l
                y: root.offset + root.rise
                width: Math.max(0, root.r - root.l)
                height: root.b - root.rise
                radius: root.c
                color: BarTone.menu
                gradient: root.clear < 1 ? leaving : null
                border.color: Theme.hairline
                Gradient {   // from the shade it has joined to its own
                    id: leaving
                    GradientStop { position: -root.rise / Math.max(1, root.b - root.rise); color: BarTone.between(BarTone.color, BarTone.menu, root.clear) }
                    GradientStop { position: Math.min(1, (root.fade - root.rise) / Math.max(1, root.b - root.rise)); color: BarTone.menu }
                }
            }
        }
    }
}
