import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common

// The window switcher: a card per window, in the middle of the focused screen. With no background
// (Switcher.background) only the icons, with the dock's shadow, and the chosen one grows as in the
// dock; in glass, a highlight slides to it. It grows in with the spring. Nothing exists while closed.
Scope {
    id: root

    Spring { id: reveal; target: Switcher.open ? 1 : 0 }

    LazyLoader {
        active: Switcher.open || reveal.value > 0.005

        PanelWindow {
            id: panel
            readonly property int cell: Theme.switcherCell
            readonly property int pad: Theme.switcherPadding
            readonly property int gap: Theme.switcherGap
            // Breaks into rows when they do not fit, with room left at the sides.
            readonly property int count: Switcher.windows.length
            readonly property int perRow: Math.max(1, Math.min(count, Math.floor((width - 160 - 2 * pad + gap) / (cell + gap))))
            readonly property int rows: Math.ceil(count / perRow)
            readonly property real glassWidth: perRow * (cell + gap) - gap + 2 * pad
            readonly property real glassHeight: rows * (cell + gap) - gap + pad + Theme.switcherTitle

            visible: true
            color: "transparent"
            screen: Quickshell.screens.find(s => s.name === Switcher.screenName) ?? Quickshell.screens[0]
            // The whole screen, so that a click anywhere else closes it. What is clear is not blurred.
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            // Shares the rule of what it looks like: the bare dock blurs only what is almost solid.
            WlrLayershell.namespace: Switcher.bare ? "kyma-dock-bare" : "kyma-menu"
            // Exclusive: it has to see Super being let go.
            WlrLayershell.keyboardFocus: Switcher.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            ClickGuard {}
            MouseArea {
                anchors.fill: parent
                enabled: Switcher.open
                onClicked: Switcher.close()
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right) Switcher.next(1);
                    else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left) Switcher.next(-1);
                    else if (event.key === Qt.Key_Down) Switcher.next(panel.perRow);
                    else if (event.key === Qt.Key_Up) Switcher.next(-panel.perRow);
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) Switcher.choose();
                    else if (event.key === Qt.Key_Escape) Switcher.close();
                    event.accepted = true;
                }
                Keys.onReleased: event => {
                    if (Switcher.open && (event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R || event.key === Qt.Key_Meta))
                        Switcher.choose();
                }
            }

            Rectangle {   // the glass
                id: glass
                anchors.centerIn: parent
                width: panel.glassWidth
                height: panel.glassHeight
                radius: Theme.menuRadius
                color: Switcher.bare ? "transparent" : BarTone.panel
                border { width: Switcher.bare ? 0 : 1; color: Theme.outline }
                // Grows out of the middle, and back into it.
                scale: 0.94 + 0.06 * reveal.value
                opacity: Math.max(0, Math.min(1, reveal.value * 1.6 - 0.2))

                MouseArea { anchors.fill: parent }   // a click on the glass is not one outside

                Rectangle {   // the chosen one
                    id: chosen
                    visible: !Switcher.bare
                    readonly property int column: Switcher.selected % panel.perRow
                    readonly property int line: Math.floor(Switcher.selected / panel.perRow)
                    x: panel.pad + across.value
                    y: panel.pad + down.value
                    width: panel.cell
                    height: panel.cell
                    radius: Theme.tileRadius + 4
                    color: Theme.highlight
                    Spring { id: across; target: chosen.column * (panel.cell + panel.gap) }
                    Spring { id: down; target: chosen.line * (panel.cell + panel.gap) }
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
                            height: panel.cell
                            Spring { id: grow; target: Switcher.bare && card.index === Switcher.selected ? Theme.dockZoom : 1 }
                            Image {
                                // Drawn at the grown size, with its shadow, and made smaller: sharp at
                                // both sizes, and growing only scales it, so it costs nothing.
                                anchors.centerIn: parent
                                width: Theme.switcherIcon * Theme.dockZoom
                                height: width
                                scale: grow.value / Theme.dockZoom
                                sourceSize: Qt.size(3 * width, 3 * height)   // above the pixels it is drawn with (scale 1.5)
                                source: Switcher.iconOf(card.modelData)
                                asynchronous: true
                                smooth: true
                                mipmap: true
                                layer.enabled: Switcher.bare
                                layer.smooth: true
                                layer.mipmap: true
                                layer.effect: DockShadow {}
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: Switcher.selected = card.index
                                onClicked: { Cove.tap(); Switcher.choose(); }
                            }
                        }
                    }
                }

                Column {   // the name of the chosen one, under the cards
                    layer.enabled: Switcher.bare   // over the wallpaper, the shadow keeps it readable, even a very light one
                    layer.effect: DockShadow { shadowOpacity: 0.95; shadowBlur: 0.85; shadowVerticalOffset: 1 }
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 16; rightMargin: 16; bottomMargin: 8 }
                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        font.weight: Theme.strongWeight
                        text: Switcher.current ? Switcher.nameOf(Switcher.current) : ""
                    }
                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        color: Theme.dimmed
                        text: Switcher.current?.title ?? ""
                    }
                }
            }
        }
    }
}
