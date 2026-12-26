import QtQuick
import qs.common
import qs.common.options
import qs.common.state
import qs.pieces

// The bar with a menu out, the dock and the window switcher as they are set, over the wallpaper. Drawn small, with the apps of the dock:
// each piece goes to its new side as it is chosen.
PictureFade {
    id: scene
    height: 200
    radius: Theme.settingsRadius
    strength: 0

    readonly property var apps: Dock.keys.filter(key => key !== Dock.finder && Dock.icon(key))
    function middle(side, inset) {   // of a piece lying on that side, this far from it
        return side === "left" ? Qt.point(inset, height / 2) : side === "right" ? Qt.point(width - inset, height / 2)
            : Qt.point(width / 2, side === "bottom" ? height - inset : inset);
    }
    function within(v) { return Math.max(0, Math.min(1, v)); }
    // The glass paints its material from the wallpaper, by where it is on the screen: here the scene is the screen, with no windows.
    readonly property bool fluid: Options.liquid && GraphicsInfo.api !== GraphicsInfo.Software
    readonly property var screen: ({ width: Math.max(1, width), height: height })
    component Travel: Spring { moves: true }
    component Piece: Item {   // goes round by its middle; `along` turns what is on it from a row to a column
        id: piece
        property string side
        property real inset
        property real turned: Place.isUpright(side) ? 1 : 0
        readonly property point to: scene.middle(side, inset)
        readonly property real along: turn.value * Math.PI / 2
        property real longTo
        property real thickTo
        x: cx.value; y: cy.value
        Travel { id: cx; target: piece.to.x }
        Travel { id: cy; target: piece.to.y }
        Travel { id: turn; target: piece.turned }
        readonly property real plateWidth: longTo + (thickTo - longTo) * turn.value
        readonly property real plateHeight: thickTo + (longTo - thickTo) * turn.value
    }
    component App: AppIcon {
        property string key
        source: Dock.icon(key)
        zoom: Settings.zoom
    }

    WallpaperPicture { anchors.fill: parent }

    // The menu goes back into the bar and comes out again as another style or side has it, as the real ones do.
    QtObject {
        id: chosen
        readonly property string style: Options.barStyle
        readonly property string side: Options.barSide
        readonly property bool first: Options.dockEnabled && Options.dockSide === "right" && !Place.isUpright(side)   // the dock is at the end: at the other
        readonly property string all: [style, side, first].join()
    }
    Item {
        id: menu
        property string style: chosen.style
        property string side: chosen.side
        property bool first: chosen.first
        readonly property string all: [style, side, first].join()
        readonly property bool upright: Place.isUpright(side)
        readonly property real grown: Math.max(0, out.grown())
        Spring {
            id: out
            moves: true
            target: menu.all === chosen.all ? 1 : 0
            onValueChanged: if (value < 0.02 && menu.all !== chosen.all) Qt.callLater(menu.follow)
        }
        function follow() { style = chosen.style; side = chosen.side; first = chosen.first; }
        Component.onCompleted: follow()   // from here on it changes only once it is back in the bar

        // From the inner edge of the bar to the other side of the screen
        x: side === "left" ? bar.thick : 0
        y: side === "top" ? bar.thick : 0
        width: scene.width - (upright ? bar.thick : 0)
        height: scene.height - (upright ? 0 : bar.thick)
        readonly property real gap: style === "connected" ? 0 : Theme.contextPadding * Math.min(1, 3 * grown)   // closes as it goes back
        opacity: scene.within(12 * grown)
        readonly property real along: upright ? 84 : 104
        readonly property real deep: (upright ? 104 : 84) * grown
        readonly property real from: first ? Theme.settingsMargin : (upright ? scene.height : scene.width) - along - Theme.settingsMargin
        MenuGlass {
            anchors.fill: parent
            side: menu.side
            screen: scene.screen
            windows: false
            low: true
            down: bar.thick
            detached: menu.style !== "connected"
            offset: menu.gap
            l: menu.from
            r: menu.from + menu.along
            b: menu.deep
            c: Math.min(Theme.settingsButtonRadius, menu.deep / 2)
        }
        Column {   // its lines, from its top left corner
            readonly property real far: menu.gap + menu.deep
            x: menu.side === "left" ? menu.gap + 12 : menu.side === "right" ? menu.width - far + 12 : menu.from + 12
            y: menu.side === "top" ? menu.gap + 14 : menu.side === "bottom" ? menu.height - far + 14 : menu.from + 14
            spacing: 9
            opacity: scene.within(3 * menu.grown - 2) * out.veil()
            Repeater {
                model: [44, 72, 60, 68]
                Rectangle {
                    required property int index
                    required property int modelData
                    width: modelData; height: 6; radius: 3
                    color: index === 0 ? Theme.dimmed : Theme.disabled
                }
            }
        }
    }
    Item {   // the glass of the bar, which fades to its new side
        readonly property bool upright: menu.upright
        visible: scene.fluid && opacity > 0
        opacity: scene.within(lit.value)
        Spring { id: lit; target: menu.style !== "floating" && menu.side === chosen.side && !Options.floatingBar ? 1 : 0 }
        x: menu.side === "right" ? scene.width - bar.thick : 0
        y: menu.side === "bottom" ? scene.height - bar.thick : 0
        width: upright ? bar.thick : scene.width
        height: upright ? scene.height : bar.thick
        Turned {
            side: menu.side
            Loader {
                anchors.fill: parent
                active: scene.fluid
                sourceComponent: HangGlass {
                    side: menu.side
                    screen: scene.screen
                    base: bar.thick
                    pieces: menu.style === "connected" && menu.deep > 0
                        ? [Qt.vector4d(menu.from, menu.from + menu.along, Math.max(1, 2 * corner), corner)] : []
                    readonly property real corner: Math.min(Theme.settingsButtonRadius, menu.deep / 2)
                }
            }
        }
    }

    Piece {
        id: bar
        readonly property int thick: 16
        side: Options.barSide
        inset: thick / 2
        longTo: Place.isUpright(side) ? scene.height : scene.width
        thickTo: thick
        Rectangle {
            anchors.centerIn: parent
            width: bar.plateWidth; height: bar.plateHeight
            visible: !scene.fluid
            color: BarTone.color
            opacity: scene.within(strip.value)
            Spring { id: strip; target: Options.floatingBar ? 0 : 1 }
        }
        Repeater {   // the mark and the workspaces, the clock, what is at the end: from the middle, along the bar
            model: [{ end: -1, at: 14, size: 6 }, { end: -1, at: 30, size: 6, long: 14 }, { end: -1, at: 45, size: 5 }, { end: 0, at: 0, size: 5, long: 44 },
                { end: 1, at: 50, size: 6 }, { end: 1, at: 38, size: 6 }, { end: 1, at: 26, size: 6 }, { end: 1, at: 14, size: 6 }]
            Rectangle {
                required property var modelData
                readonly property real off: modelData.end * (reach.value / 2 - modelData.at)
                width: modelData.long ?? modelData.size
                height: modelData.size
                radius: height / 2
                x: Math.cos(bar.along) * off - width / 2
                y: Math.sin(bar.along) * off - height / 2
                rotation: bar.along * 180 / Math.PI
                color: BarTone.barInk
            }
        }
        Travel { id: reach; target: bar.longTo }
    }

    Piece {
        id: dock
        readonly property var shown: scene.apps.slice(0, 6)
        readonly property int cell: 26
        readonly property int thick: 32
        readonly property real away: Theme.contextPadding + thick / 2
        side: Options.dockSide
        inset: Options.dockEnabled ? away + (Options.dockSide === Options.barSide ? bar.thick : 0) : -thick
        longTo: shown.length * cell + 8
        thickTo: thick
        AppGlass {
            anchors.centerIn: parent
            opacity: scene.within(Dock.plate)
            visible: opacity > 0
            width: dock.plateWidth; height: dock.plateHeight
            radius: dock.thick * Theme.dockRadius / Theme.dockHeight
            screen: scene.screen
            place: Qt.point(dock.x + x, dock.y + y)
            free: true
        }
        AppShelf {
            id: shelf   // under the icons: at the edge of the screen, whichever it is
            readonly property real thin: dock.thick * Theme.shelfHeight / Theme.dockHeight
            opacity: scene.within(Dock.shelf)
            visible: opacity > 0
            upright: turnedShelf.value > 0.5
            width: dock.longTo + (thin - dock.longTo) * turnedShelf.value
            height: thin + (dock.longTo - thin) * turnedShelf.value
            x: shelfX.value - width / 2
            y: shelfY.value - height / 2
            Travel { id: turnedShelf; target: Place.isUpright(dock.side) ? 1 : 0 }
            Travel { id: shelfX; target: (dock.side === "left" ? -1 : dock.side === "right" ? 1 : 0) * (dock.thick - shelf.thin) / 2 }
            Travel { id: shelfY; target: (dock.side === "top" ? -1 : dock.side === "bottom" ? 1 : 0) * (dock.thick - shelf.thin) / 2 }
        }
        Repeater {
            model: dock.shown
            App {
                required property int index
                required property string modelData
                readonly property real off: (index - (dock.shown.length - 1) / 2) * dock.cell
                key: modelData
                width: 22; height: 22
                x: Math.cos(dock.along) * off - width / 2
                y: Math.sin(dock.along) * off - height / 2
            }
        }
    }

    Item {   // the switcher, in the middle as on the screen, with the second one chosen
        id: switcher
        readonly property var shown: scene.apps.slice(0, 4)
        readonly property int cell: 44
        readonly property bool glassy: Options.switcherChosen === "glass"
        visible: shown.length > 1
        Spring { id: plate; target: switcher.glassy ? 1 : 0 }
        Spring { id: ledge; target: Options.switcherChosen === "shelf" ? 1 : 0 }
        anchors.centerIn: parent
        width: shown.length * cell + 12
        height: cell + 12
        AppGlass {
            anchors.fill: parent
            opacity: scene.within(plate.value)
            visible: opacity > 0
            radius: Theme.tileRadius + 2
            screen: scene.screen
            place: Qt.point(switcher.x, switcher.y)
            free: true
        }
        AppShelf {
            opacity: scene.within(ledge.value)
            visible: opacity > 0
            anchors.bottom: parent.bottom
            width: parent.width
            height: 14
        }
        Rectangle {
            opacity: scene.within(plate.value)
            x: 6 + switcher.cell; y: 6
            width: switcher.cell; height: switcher.cell
            radius: Theme.settingsButtonRadius
            color: Theme.highlight
        }
        Repeater {
            model: switcher.shown
            App {
                required property int index
                required property string modelData
                key: modelData
                width: 30; height: 30
                x: 6 + index * switcher.cell + (switcher.cell - width) / 2
                y: 6 + (switcher.cell - height) / 2
                scale: index === 1 ? 1 + (Theme.dockZoom - 1) * (1 - plate.value) : 1
            }
        }
    }
}
