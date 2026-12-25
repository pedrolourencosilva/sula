import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.pieces
import qs.state

// The region screenshot (state/Screenshot.qml): the screen where Print was pressed freezes, then the
// shade, outline and dimensions are drawn over it. Drawn by the GPU, so only the
// selection changes while dragging (slurp redrew a whole 4K screen in the CPU on every move).
// Nothing exists while closed.
LazyLoader {
    active: Screenshot.shown

    Variants {
        model: Quickshell.screens.filter(screen => screen.name === Screenshot.monitorName)

        Scope {
            id: place
            required property var modelData

            // The picture in a window of its own, under the selection's: drawn once, not on every move
            // (in one window, the 4K picture was drawn again with each frame of the drag).
            FrozenScreen {
                id: frozen
                screen: place.modelData
                visible: Screenshot.open || Screenshot.lending   // given up, the live screen is back at once
                WlrLayershell.namespace: "sula-shot-picture"
            }

            Timer {
                interval: 2000
                running: Screenshot.open && !frozen.drawn
                onTriggered: Screenshot.cancel()
            }

            PanelWindow {
                id: win
                readonly property var modelData: place.modelData
                readonly property bool here: Screenshot.screenName === modelData.name
                // White with every material: the shade is dark in all of them, and the ink of Light is lost on a dark screen.
                readonly property color ink: Theme.ink(Theme.strong ? 1 : 0.92, 1, 0)
                readonly property rect region: here ? Screenshot.region : Qt.rect(0, 0, 0, 0)

                screen: modelData
                // Map after the picture so Hyprland stacks the shade on top of it.
                visible: (Screenshot.open && frozen.drawn) || reveal.value > 0.005
                color: "transparent"
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "sula-shot"
                WlrLayershell.keyboardFocus: Screenshot.open && !Screenshot.taking
                    ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
                mask: Region { item: Screenshot.open ? catcher : null }   // going out, it lets everything through

                // Only once the picture is there, or the shade would be in it.
                // It stays until the shot leaves for the corner, or for the editor, which has its own.
                Spring { id: reveal; target: Screenshot.open && frozen.drawn || Screenshot.lending && !Shot.aloft && !Shot.editing ? 1 : 0 }
                Connections {
                    target: reveal
                    function onValueChanged() { win.check(); }
                }
                Connections {   // given up before the picture came: there is no shade to wait for
                    target: Screenshot
                    function onOpenChanged() { win.check(); }
                }
                function check() { if (!Screenshot.open && reveal.value < 0.005) Screenshot.gone(); }

                Item {
                    anchors.fill: parent
                    opacity: reveal.value

                    Item {   // around the region; a point off it while grim reads, as its edge may be in the middle of a pixel
                        id: hole
                        readonly property int off: Screenshot.taking ? 1 : 0
                        x: win.region.x - off; y: win.region.y - off
                        width: win.region.width + 2 * off; height: win.region.height + 2 * off
                    }
                    Shade { width: parent.width; height: hole.y }
                    Shade { y: hole.y + hole.height; width: parent.width; height: parent.height - y }
                    Shade { y: hole.y; width: hole.x; height: hole.height }
                    Shade {
                        x: hole.x + hole.width; y: hole.y
                        width: parent.width - x; height: hole.height
                    }

                    // The line, just outside, so it never covers what is taken: white, with a dark one around it,
                    // so one of the two stands out on any screen.
                    Rectangle {
                        visible: win.region.width > 0 && win.region.height > 0 && !Screenshot.taking
                        x: win.region.x - 2; y: win.region.y - 2
                        width: win.region.width + 4; height: win.region.height + 4
                        color: "transparent"
                        border { width: 1; color: Theme.dark }
                    }
                    Rectangle {
                        visible: win.region.width > 0 && win.region.height > 0 && !Screenshot.taking
                        x: win.region.x - 1; y: win.region.y - 1
                        width: win.region.width + 2; height: win.region.height + 2
                        color: "transparent"
                        border { width: 1; color: win.ink }
                    }

                    PopupGlass {   // the size of the image, in its own pixels, and what Shift does (Pedro, 2026-12-24); under the selection, or over it at the bottom
                        id: plate
                        readonly property real ratio: win.modelData.devicePixelRatio
                        readonly property bool wanted: win.region.width > 0 && win.region.height > 0
                        visible: !Screenshot.taking && (wanted || reveal.value > 0.98)   // made before the drag, which its picture would stop for a moment
                        opacity: Math.max(0.0015, shown.value)   // not before it has the picture of what is behind, or it would be in it
                        screen: win.modelData
                        place: Qt.point(x, y)
                        width: size.implicitWidth + 16; height: size.implicitHeight + 8
                        x: Math.max(0, Math.min(win.width - width, win.region.x - 2))
                        y: win.region.y + win.region.height + 8 + height <= win.height
                            ? win.region.y + win.region.height + 8 : Math.max(0, win.region.y - 8 - height)
                        radius: Theme.contextRowRadius
                        Spring { id: shown; target: plate.wanted && plate.ready ? 1 : 0 }

                        Row {
                            id: size
                            anchors.centerIn: parent
                            spacing: 14
                            Label { text: Math.round(win.region.width * plate.ratio) + " × " + Math.round(win.region.height * plate.ratio) }
                            Label { text: "Shift · Edit"; color: Theme.dimmed }
                        }
                    }
                }

                ClickGuard {}
                Loader {
                    active: win.visible && Screenshot.open && !Screenshot.taking
                    source: "ScreenshotPointerFence.qml"
                }
                MouseArea {
                    id: catcher
                    anchors.fill: parent
                    enabled: Screenshot.open && !Screenshot.taking
                    cursorShape: Qt.CrossCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: mouse => {
                        if (mouse.button === Qt.RightButton) Screenshot.cancel();
                        else Screenshot.begin(win.modelData.name, mouse.x, mouse.y);
                    }
                    onCanceled: Screenshot.cancel()
                    onPositionChanged: mouse => { if (win.here) Screenshot.drag(mouse.x, mouse.y, win.width, win.height); }
                    onReleased: mouse => {
                        if (mouse.button !== Qt.LeftButton || !win.here) return;
                        Screenshot.drag(mouse.x, mouse.y, win.width, win.height);   // a quick release can come before the last move
                        Screenshot.end(win.modelData, (mouse.modifiers & Qt.ShiftModifier) !== 0);
                    }
                }

                Item {
                    anchors.fill: parent
                    focus: true
                    Keys.onEscapePressed: Screenshot.cancel()
                }
            }
        }
    }

    component Shade: Rectangle { color: Theme.background }
}
