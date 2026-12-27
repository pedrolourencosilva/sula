import QtQuick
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
            readonly property int cell: Theme.switcherCell
            readonly property int pad: Theme.switcherPadding
            readonly property int gap: Theme.switcherGap
            // A line under each row for the titles of the windows of the same app, when there are any
            readonly property int caption: Switcher.titled ? Math.ceil(metrics.height) + (Switcher.glass ? 0 : 4) : 0
            readonly property int line: cell + caption
            FontMetrics { id: metrics; font { family: Theme.fontFamily; pixelSize: Theme.fontSize } }
            // Breaks into rows when they do not fit, with room left at the sides.
            readonly property int count: Switcher.windows.length
            readonly property int perRow: Math.max(1, Math.min(count, Math.floor((width - 160 - 2 * pad + gap) / (cell + gap))))
            readonly property int rows: Math.ceil(count / perRow)
            readonly property real glassWidth: perRow * (cell + gap) - gap + 2 * pad
            readonly property real glassHeight: rows * (line + gap) - gap + pad + Theme.switcherTitle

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
            BackgroundEffect.blurRegion: !Blur.off && Switcher.glass && blurring && !(Options.liquid && Options.dockOptic === "apple")
                && (!Options.liquid || Dock.over(screen, Qt.rect((width - glassWidth) / 2, (height - glassHeight) / 2, glassWidth, glassHeight))) ? under : null
            Region {
                id: under
                x: Math.round((panel.width - width) / 2)
                y: Math.round((panel.height - height) / 2)
                width: Math.round(glass.width * glass.scale)
                height: Math.round(glass.height * glass.scale)
                radius: Theme.menuRadius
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
                    else if (event.key === Qt.Key_Down) Switcher.next(panel.perRow);
                    else if (event.key === Qt.Key_Up) Switcher.next(-panel.perRow);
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
                    anchors.fill: parent
                    radius: Theme.menuRadius
                    visible: Switcher.glass
                    bend: reveal.value
                    names: Theme.switcherTitle
                    // Its window covers the screen: where it is in it is where it is on the screen
                    screen: panel.screen
                    place: Qt.point((panel.width - panel.glassWidth) / 2, (panel.height - panel.glassHeight) / 2)
                    free: !Dock.over(panel.screen, Qt.rect(place.x, place.y, panel.glassWidth, panel.glassHeight))
                }
                // Grows out of the middle, and back into it.
                scale: 0.94 + 0.06 * reveal.still(1)
                opacity: Math.max(0, Math.min(1, reveal.value * 1.6 - 0.2))

                MouseArea { anchors.fill: parent }   // a click on the glass is not one outside

                Rectangle {   // the chosen one
                    id: chosen
                    visible: Switcher.glass
                    readonly property int column: Switcher.selected % panel.perRow
                    readonly property int row: Math.floor(Switcher.selected / panel.perRow)
                    x: panel.pad + across.value
                    y: panel.pad + down.value
                    width: panel.cell
                    height: Math.max(0, tall.value)
                    radius: Theme.tileRadius + 4
                    color: Theme.highlight
                    QuickSpring { id: across; moves: true; quick: true; target: chosen.column * (panel.cell + panel.gap) }
                    QuickSpring { id: tall; moves: true; quick: true; target: Switcher.current && Switcher.titleOf(Switcher.current) !== "" ? panel.line : panel.cell }
                    QuickSpring { id: down; moves: true; quick: true; target: chosen.row * (panel.line + panel.gap) }
                }

                Repeater {
                    model: Switcher.shelf ? panel.rows : 0
                    AppShelf {
                        required property int index
                        readonly property int cards: Math.min(panel.perRow, panel.count - index * panel.perRow)
                        width: cards * (panel.cell + panel.gap) - panel.gap + 2 * panel.pad
                        y: panel.pad + index * (panel.line + panel.gap) + panel.cell - height
                        bend: reveal.value
                    }
                }

                Flow {
                    x: panel.pad
                    y: panel.pad
                    width: panel.perRow * (panel.cell + panel.gap) - panel.gap
                    spacing: panel.gap
                    Repeater {
                        model: Switcher.windows
                        Item {
                            id: card
                            required property var modelData
                            required property int index
                            width: panel.cell
                            height: panel.line
                            Spring { id: grow; moves: true; target: !Switcher.glass && card.index === Switcher.selected ? Theme.dockZoom : 1 }
                            Item {
                                id: picture
                                width: panel.cell; height: panel.cell
                                Image {
                                    id: image
                                    // Drawn at the grown size, with its shadow, and made smaller: sharp at
                                    // both sizes, and growing only scales it, so it costs nothing.
                                    anchors.centerIn: parent
                                    // Keep the bottom of the enlarged icon on its own shelf.
                                    anchors.verticalCenterOffset: Switcher.shelf
                                        ? (panel.cell - Theme.switcherIcon * grow.value) / 2 - Theme.dockEdge : 0
                                    width: Theme.switcherIcon * Theme.dockZoom
                                    height: width
                                    scale: grow.value / Theme.dockZoom
                                    sourceSize: Qt.size(3 * width, 3 * height)   // above the pixels it is drawn with (scale 1.5)
                                    source: Switcher.iconOf(card.modelData)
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
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: Switcher.selected = card.index
                                onClicked: { Cove.tap(); Switcher.selected = card.index; panel.choose(); }
                            }
                        }
                    }
                }

                Item {   // the titles of the windows of the same app, in one layer
                    visible: Switcher.titled
                    anchors.fill: parent
                    layer.enabled: visible && !Switcher.glass
                    layer.effect: DockShadow { shadowOpacity: 1; shadowVerticalOffset: 1 }
                    Repeater {
                        model: Switcher.titled ? Switcher.windows : []
                        Label {
                            required property var modelData
                            required property int index
                            readonly property bool chosen: index === Switcher.selected
                            x: panel.pad + index % panel.perRow * (panel.cell + panel.gap)
                            y: panel.pad + Math.floor(index / panel.perRow) * (panel.line + panel.gap) + panel.cell - (Switcher.glass ? 12 : 4)
                            width: panel.cell
                            height: Math.ceil(metrics.height)
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: Switcher.titleOf(modelData)
                            color: chosen || !Switcher.glass ? Theme.text : Theme.dimmed
                            font.weight: chosen ? Theme.strongWeight : Theme.normalWeight
                            style: Switcher.glass ? Text.Normal : Text.Outline
                            styleColor: Theme.lightGlass ? Qt.alpha(Theme.paper, Theme.menuGlass.a) : Theme.menuGlass
                        }
                    }
                }
                Column {   // keep the names readable even over a white window
                    visible: Switcher.current !== null
                    layer.enabled: visible
                    layer.effect: DockShadow {   // light on the glass, which is darker under them
                        shadowOpacity: Switcher.glass ? Theme.dockShadowStrength : 1
                        shadowVerticalOffset: 1
                    }
                    anchors {
                        left: parent.left; right: parent.right; bottom: parent.bottom
                        leftMargin: Theme.sectionGap; rightMargin: Theme.sectionGap; bottomMargin: Theme.dockPadding
                    }
                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        style: Switcher.glass ? Text.Normal : Text.Outline
                        styleColor: Theme.lightGlass ? Qt.alpha(Theme.paper, Theme.menuGlass.a) : Theme.menuGlass   // an edge of the other tone
                        elide: Text.ElideRight
                        font.weight: Theme.strongWeight
                        text: Switcher.current ? Switcher.nameOf(Switcher.current) : ""
                    }
                    Label {
                        width: parent.width
                        visible: text.length > 0
                        horizontalAlignment: Text.AlignHCenter
                        style: Switcher.glass ? Text.Normal : Text.Outline
                        styleColor: Theme.lightGlass ? Qt.alpha(Theme.paper, Theme.menuGlass.a) : Theme.menuGlass   // an edge of the other tone
                        elide: Text.ElideMiddle
                        text: Switcher.current?.title ?? ""
                    }
                }
            }
        }
    }
}
