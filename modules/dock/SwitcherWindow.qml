import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// The selected icon grows on the shelf or without a background. On glass a highlight slides
// to it. The switcher grows in with the spring. Nothing exists while closed. It takes the keyboard from the start, not
// drawn yet (`Switcher.shown`): only what is drawn waits, and with it the pointer, which goes to the windows meanwhile.
Scope {
    id: root
    property string pendingAddress: ""

    Spring { id: reveal; target: Switcher.shown && Switcher.open ? 1 : 0 }

    LazyLoader {
        active: Switcher.open || root.pendingAddress !== "" || reveal.value > 0.005

        PanelWindow {
            id: panel
            // One icon per app and low, after fSwitcher
            readonly property int cell: Theme.switcherCell
            readonly property int tile: Theme.switcherTile
            readonly property int pad: Theme.switcherPadding
            readonly property int gap: Theme.switcherGap
            readonly property int nameRoom: Theme.switcherName
            readonly property int line: tile + nameRoom - gap
            // Breaks into rows when they do not fit, with room left at the sides.
            readonly property int count: Switcher.apps.length
            readonly property int perRow: Math.max(1, Math.min(count, Math.floor((width - 160 - 2 * pad + gap) / (cell + gap))))
            readonly property int rows: Math.ceil(count / perRow)
            readonly property int rowWidth: perRow * (cell + gap) - gap
            readonly property real glassWidth: Math.max(rowWidth + 2 * pad, 2.2 * glassHeight / rows)   // never as tall as it is wide
            readonly property real glassHeight: pad + rows * (line + gap)
            readonly property real left: (glassWidth - rowWidth) / 2
            readonly property real middleOfChosen: left + (Switcher.appIndex % perRow) * (cell + gap) + cell / 2
            readonly property bool thumbs: Options.switcherPreview === "thumbnail"
            readonly property bool fullSize: Options.switcherPreview === "full"
            // The part of the screen whose picture the glass draws from: the switcher and, with them, the small windows over it
            readonly property rect glassPart: {
                const x = (width - glassWidth) / 2 - 48, y = (height - glassHeight) / 2 - 48;
                if (!thumbs) return Qt.rect(x, y, glassWidth + 96, glassHeight + 96);
                const top = Math.max(0, y - Theme.previewHeight - 20);
                return Qt.rect(0.1 * width, top, 0.8 * width, y + glassHeight + 96 - top);
            }

            function choose() {
                root.pendingAddress = Switcher.current?.address ?? "";
                Switcher.close();
                if (!keyboard.Window.active) focusChosenWindow();
            }

            function focusChosenWindow() {
                const address = root.pendingAddress;
                root.pendingAddress = "";
                if (address && !Switcher.open) Switcher.focusWindow(address);
            }

            visible: true
            color: "transparent"
            screen: Quickshell.screens.find(s => s.name === Switcher.screenName) ?? Quickshell.screens[0]
            // The whole screen, so that a click anywhere else closes it. What is clear is not blurred.
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-switcher"
            // Exclusive: it has to see the key that holds it open being let go.
            WlrLayershell.keyboardFocus: Switcher.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Switcher.open && Switcher.shown ? null : emptyMask
            Region { id: emptyMask }

            // Over a window the glass blurs, as the dock's
            // Only once grown: Hyprland redoes the blur on every frame the glass moves, which held the
            // opening at half the rate (measured). It stays on while closing, until 0.15.
            property bool blurring: false
            readonly property bool grown: Switcher.open && reveal.value > 0.98
            onGrownChanged: if (grown) blurring = true
            readonly property bool faded: reveal.value <= 0.15
            onFadedChanged: if (faded) blurring = false
            BackgroundEffect.blurRegion: !Blur.off && Switcher.glass && blurring && !plate.whole
                && (!Options.liquid || Dock.over(screen, Qt.rect((width - glassWidth) / 2, (height - glassHeight) / 2, glassWidth, glassHeight))) ? under : null
            Region {
                id: under
                x: Math.round((panel.width - width) / 2)
                y: Math.round((panel.height - height) / 2)
                width: Math.round(glass.width * glass.scale)
                height: Math.round(glass.height * glass.scale)
                radius: Theme.menuRadius
            }
            Loader {   // The chosen window at its own size, under the switcher
                id: whole
                anchors.fill: parent
                active: panel.fullSize
                opacity: Math.max(0.0015, Math.min(1, reveal.value))
                sourceComponent: SwitcherFull { screen: panel.screen; onPicked: panel.choose() }
            }
            Item {   // what the glass is over then: what is really behind, and that window on top
                id: scene
                visible: false
                width: panel.glassPart.width; height: panel.glassPart.height
                clip: true
                Rectangle { anchors.fill: parent; color: Theme.dark }
                ShaderEffectSource { anchors.fill: parent; sourceItem: panel.fullSize ? plate.lending : null; visible: sourceItem !== null }
                ShaderEffectSource { anchors.fill: parent; sourceItem: panel.fullSize ? whole : null; sourceRect: panel.glassPart }
            }
            ShaderEffectSource { id: flat; sourceItem: panel.fullSize ? scene : null; visible: false; width: scene.width; height: scene.height }
            MultiEffect {
                id: soft
                width: scene.width; height: scene.height
                source: panel.fullSize ? flat : null
                visible: false
                autoPaddingEnabled: false
                blurEnabled: true; blur: 1; blurMax: 10   // as Underneath
                layer.enabled: panel.fullSize
            }
            ClickGuard {}
            MouseArea {
                anchors.fill: parent
                enabled: Switcher.open && Switcher.shown
                onClicked: Switcher.close()
            }

            Item {
                id: keyboard
                anchors.fill: parent
                focus: true
                // Wait for Wayland to acknowledge the release before asking Hyprland to focus a window.
                Window.onActiveChanged: if (Window.active) stillHeld.running = true; else panel.focusChosenWindow()
                // A tap can be over before the keyboard is here, and the key was let go with nobody to hear it: the switcher stayed open.
                // Asked once, as the keyboard comes. A Hyprland that cannot tell counts as held.
                Process {
                    id: stillHeld
                    command: ["hyprctl", "eval", `local held = false
                        for _, key in ipairs({ "Super", "Alt", "Meta", "Control" }) do held = held or hl.is_key_down(key .. "_L") or hl.is_key_down(key .. "_R") end
                        error(tostring(held))`]
                    stdout: StdioCollector { onStreamFinished: if (Switcher.open && /: false\s*$/.test(text)) panel.choose() }
                }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                        const backwards = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier);
                        Switcher.next(backwards ? -1 : 1, !event.isAutoRepeat);
                    } else if (event.key === Qt.Key_Right) Switcher.next(1);
                    else if (event.key === Qt.Key_Left) Switcher.next(-1);
                    else if (event.key === Qt.Key_Down) Switcher.nextApp(panel.rows > 1 ? panel.perRow : 1);
                    else if (event.key === Qt.Key_Up) Switcher.nextApp(panel.rows > 1 ? -panel.perRow : -1);
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) panel.choose();
                    else if (event.key === Qt.Key_Escape) Switcher.close();
                    event.accepted = true;
                }
                // Super, Alt or Ctrl, whichever its shortcut has: the last one let go. The event still counts the key it is about.
                // With Shift down, Alt says it is Meta.
                readonly property var holds: ({ [Qt.Key_Super_L]: Qt.MetaModifier, [Qt.Key_Super_R]: Qt.MetaModifier, [Qt.Key_Alt]: Qt.AltModifier,
                    [Qt.Key_Meta]: Qt.MetaModifier | Qt.AltModifier, [Qt.Key_Control]: Qt.ControlModifier })
                Keys.onReleased: event => {
                    const own = holds[event.key];
                    if (Switcher.open && own && !(event.modifiers & (Qt.MetaModifier | Qt.AltModifier | Qt.ControlModifier) & ~own))
                        panel.choose();
                }
            }

            Item {   // the switcher
                id: glass
                anchors.centerIn: parent
                width: panel.glassWidth
                height: panel.glassHeight
                AppGlass {
                    id: plate
                    anchors.fill: parent
                    radius: Theme.menuRadius
                    visible: Switcher.glass
                    bend: reveal.value
                    names: panel.nameRoom
                    // Its window covers the screen: where it is in it is where it is on the screen
                    screen: panel.screen
                    place: Qt.point((panel.width - panel.glassWidth) / 2, (panel.height - panel.glassHeight) / 2)
                    underPart: panel.glassPart
                    free: !Dock.over(panel.screen, panel.glassPart)
                    lent: panel.fullSize ? soft : null
                    lentPart: panel.glassPart
                }
                // Grows out of the middle, and back into it.
                scale: 0.94 + 0.06 * reveal.still(1)
                opacity: Math.max(0, Math.min(1, reveal.value * 1.6 - 0.2))

                MouseArea { anchors.fill: parent }   // a click on the glass is not one outside

                Loader {   // The windows of the chosen app in small
                    active: panel.thumbs
                    y: -Theme.settingsTileGap
                    sourceComponent: SwitcherPreview {
                        screen: panel.screen
                        origin: Qt.point((panel.width - panel.glassWidth) / 2, (panel.height - panel.glassHeight) / 2 - Theme.settingsTileGap)
                        behind: plate.lending
                        behindPart: panel.glassPart
                        paper: plate.paper
                        room: origin.y - Theme.barHeight - Theme.sectionGap
                        middle: panel.middleOfChosen
                        leftmost: Theme.sectionGap - origin.x
                        rightmost: panel.width - Theme.sectionGap - origin.x
                        onPicked: panel.choose()
                    }
                }

                Rectangle {   // the chosen one
                    id: chosen
                    visible: Switcher.glass
                    readonly property int column: Math.max(0, Switcher.appIndex) % panel.perRow
                    readonly property int row: Math.floor(Math.max(0, Switcher.appIndex) / panel.perRow)
                    x: panel.left + across.value
                    y: panel.pad + down.value
                    width: panel.cell
                    height: panel.tile
                    radius: Theme.tileRadius + 4
                    color: Theme.highlight
                    QuickSpring { id: across; moves: true; quick: true; target: chosen.column * (panel.cell + panel.gap) }
                    QuickSpring { id: down; moves: true; quick: true; target: chosen.row * (panel.line + panel.gap) }
                }

                Repeater {
                    model: Switcher.shelf ? panel.rows : 0
                    AppShelf {
                        required property int index
                        readonly property int cards: Math.min(panel.perRow, panel.count - index * panel.perRow)
                        width: cards * (panel.cell + panel.gap) - panel.gap + 2 * panel.pad
                        x: panel.left - panel.pad
                        y: panel.pad + index * (panel.line + panel.gap) + panel.tile - height
                        bend: reveal.value
                    }
                }

                Flow {
                    x: panel.left
                    y: panel.pad
                    width: panel.rowWidth
                    spacing: panel.gap
                    Repeater {
                        model: Switcher.apps
                        Item {
                            id: card
                            required property var modelData
                            required property int index
                            readonly property bool chosen: index === Switcher.appIndex
                            width: panel.cell
                            height: panel.line
                            QuickSpring { id: grow; moves: true; quick: true; target: !Switcher.glass && card.chosen ? Theme.dockZoom : 1 }
                            Item {
                                id: picture
                                width: panel.cell; height: panel.tile - (Switcher.glass ? 8 : 0)   // the dots go under it
                                Image {
                                    id: image
                                    // Drawn at the grown size, with its shadow, and made smaller: sharp at
                                    // both sizes, and growing only scales it, so it costs nothing.
                                    anchors.centerIn: parent
                                    // Keep the bottom of the enlarged icon on its own shelf.
                                    anchors.verticalCenterOffset: Switcher.shelf
                                        ? (parent.height - Theme.switcherIcon * grow.value) / 2 - Theme.dockEdge
                                        : Switcher.glass ? 0 : (parent.height - Theme.switcherIcon * grow.value) / 2 - 12   // over the dots
                                    width: Theme.switcherIcon * Theme.dockZoom
                                    height: width
                                    scale: grow.value / Theme.dockZoom
                                    sourceSize: Qt.size(3 * width, 3 * height)   // above the pixels it is drawn with (scale 1.5)
                                    source: Switcher.iconOf(card.modelData.window)
                                    asynchronous: true
                                    smooth: true
                                    mipmap: true
                                    layer.enabled: !Switcher.glass
                                    layer.smooth: true
                                    layer.mipmap: true
                                    layer.effect: DockShadow {}
                                }
                                Loader {   // one with no icon: the symbol the dock gives it, on a plate, to show over any window
                                    active: image.source.toString() === "" || image.status === Image.Error
                                    anchors.centerIn: image
                                    scale: image.scale
                                    sourceComponent: Rectangle {
                                        width: 0.8 * image.width; height: width   // as the icons, which leave room around them
                                        radius: 0.22 * width
                                        color: Qt.alpha(Options.light ? Theme.paperPopup : BarTone.popup, 1)
                                        border { width: 1; color: Theme.outline }
                                        Icon { anchors.centerIn: parent; path: Icons.apps; size: 0.7 * parent.width }
                                        layer.enabled: !Switcher.glass
                                        layer.smooth: true
                                        layer.effect: DockShadow {}
                                    }
                                }
                            }
                            Row {   // a dot for each window of an app with several, the chosen one lit
                                visible: card.modelData.count > 1
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: panel.tile - height - Theme.switcherDot
                                spacing: 4
                                layer.enabled: visible && !Switcher.glass
                                layer.effect: DockShadow {}
                                Repeater {
                                    model: Math.min(6, card.modelData.count)
                                    Rectangle {
                                        id: dot
                                        required property int index
                                        readonly property bool lit: card.chosen && index === Math.min(5, Switcher.selected - card.modelData.first)
                                        width: Theme.switcherDot; height: width; radius: width / 2
                                        color: Theme.text
                                        opacity: 0.4 + 0.6 * bright.value
                                        QuickSpring { id: bright; quick: true; target: dot.lit ? 1 : 0 }
                                    }
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: if (!card.chosen) Switcher.selected = card.modelData.first
                                onClicked: { Cove.tap(); if (!card.chosen) Switcher.selected = card.modelData.first; panel.choose(); }
                            }
                        }
                    }
                }

                Label {   // the name of the chosen app, under its icon: readable even over a white window
                    id: name
                    layer.enabled: true
                    layer.effect: DockShadow {   // light on the glass, which is darker under them
                        shadowOpacity: Switcher.glass ? Theme.dockShadowStrength : 1
                        shadowVerticalOffset: 1
                    }
                    readonly property real most: panel.glassWidth - 2 * Theme.dockPadding
                    width: Math.min(implicitWidth, most)
                    x: Math.round(Math.max(Theme.dockPadding, Math.min(panel.glassWidth - Theme.dockPadding - width, along.value - width / 2)))
                    y: panel.pad + chosen.row * (panel.line + panel.gap) + panel.tile + (panel.nameRoom - height) / 2 - 1
                    QuickSpring { id: along; moves: true; quick: true; target: panel.middleOfChosen }
                    style: Switcher.glass ? Text.Normal : Text.Outline
                    styleColor: Theme.lightGlass ? Qt.alpha(Theme.paper, Theme.menuGlass.a) : Theme.menuGlass   // an edge of the other tone
                    elide: Text.ElideRight
                    font.weight: Theme.strongWeight
                    text: Switcher.current ? Switcher.nameOf(Switcher.current) : ""
                }
            }
        }
    }
}
