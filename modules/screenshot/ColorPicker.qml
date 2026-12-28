import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.pieces

// The colour picker: a glass over the frozen screens, and the colour under the pointer copied with a click.
Scope {
    id: picker
    property bool open: false
    property bool sampling: false

    function toggle() {
        if (!sampling) open = !open;
    }

    property real level: 3   // each pixel is 2^level large, and at 0 there is no lens; one for all the screens
    readonly property bool magnified: level >= 0.5   // a touchpad moves it by less than one
    function zoomBy(steps) {
        if (open && !sampling) level = Math.max(0, Math.min(4, level + steps));
    }
    onOpenChanged: if (open && !lenses) level = 3
    property int lenses: 0   // screens with a lens or an eyedropper in sight, also while they go back into the pointer: the windows wait for them

    function pick(name, x, y) {
        if (sampling) return;
        sampling = true;
        sample.command = [Quickshell.shellDir + "/scripts/pick-color", name, String(x), String(y)];
        sampleDelay.start();
    }

    // Let the glyph clear before grim reads the pixel. Keep the input layer in place
    // during the capture so the window underneath does not gain hover in between.
    Timer { id: sampleDelay; interval: 130; onTriggered: sample.running = true }
    Process {
        id: sample
        onRunningChanged: {
            if (!running) {
                picker.open = false;
                picker.sampling = false;
            }
        }
        onExited: exitCode => {
            if (exitCode !== 0) console.warn("Color picker could not complete the selection");
        }
    }

    LazyLoader {
        active: picker.open || picker.lenses > 0
        Variants {
            model: Quickshell.screens

            PanelWindow {
                id: overlay
                required property var modelData
                screen: modelData
                color: "transparent"
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "sula-color-picker"
                WlrLayershell.keyboardFocus: picker.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
                mask: picker.open ? null : nothing
                Region { id: nothing }

                ClickGuard {}

                Loader {
                    id: picture
                    anchors.fill: parent
                    active: false
                    sourceComponent: ScreencopyView {
                        captureSource: overlay.modelData
                        live: false
                        paintCursor: false
                    }
                }

                // The picture is taken as the pointer comes to this screen, before the eyedropper is drawn, and kept until it leaves:
                // the lens comes back at once, and the eyedropper never has to hide for another one.
                readonly property bool here: picker.open && aim.containsMouse
                readonly property bool wanted: here && picker.magnified
                readonly property bool ready: picture.item?.hasContent ?? false
                readonly property bool settled: ready || late   // false until there is a picture, so the eyedropper cannot show before
                property bool drawn: false   // the lens, faint: its first frame is slow
                property bool late: false    // no picture came: the eyedropper alone
                readonly property bool live: come.value > 0 || grow.value > 0   // the lens or the eyedropper, also on their way back
                onHereChanged: {
                    if (here) picture.active = true;
                    else if (!live) release();
                }
                onLiveChanged: {
                    if (!live && !here) release();
                    picker.lenses += live ? 1 : -1;   // last: the window may go with it
                }
                Component.onDestruction: if (live) picker.lenses--
                onReadyChanged: if (ready) lensDrawn.then(() => overlay.drawn = true)
                function release() {
                    picture.active = false;
                    drawn = false;
                    late = false;
                }
                AfterDrawn { id: lensDrawn }
                Timer {
                    interval: 2000
                    running: overlay.here && !overlay.settled
                    onTriggered: overlay.late = true
                }
                Spring {
                    id: come
                    target: overlay.wanted && overlay.ready && overlay.drawn ? 1 : 0
                }
                QuickSpring {   // with the lens. After a click it has to be gone before the pixel under it is read
                    id: grow
                    quick: picker.sampling
                    target: overlay.here && !picker.sampling && (overlay.drawn || overlay.late) ? 1 : 0
                }
                Spring { id: zoom; target: Math.max(1, picker.level) }

                MouseArea {
                    id: aim
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.BlankCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onWheel: wheel => picker.zoomBy(wheel.angleDelta.y / 120)
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) picker.toggle();
                        else if (overlay.settled) picker.pick(overlay.modelData.name, mouse.x / width, mouse.y / height);
                    }
                }

                Item {
                    focus: true
                    Keys.onEscapePressed: picker.toggle()
                    Keys.onPressed: e => {
                        if (e.text === "+" || e.key === Qt.Key_Equal) picker.zoomBy(1);
                        else if (e.text === "-") picker.zoomBy(-1);
                    }
                }

                Loader {
                    active: overlay.ready
                    anchors.fill: parent
                    sourceComponent: Item {
                        // Cache the frozen frame once. Move only the clipped texture under the lens.
                        Rectangle {
                            id: lens
                            width: Theme.pickerSwatch
                            height: width
                            x: aim.mouseX + width + Theme.iconSize <= parent.width
                                ? aim.mouseX + Theme.iconSize : aim.mouseX - width - Theme.iconSize
                            y: Math.max(0, Math.min(parent.height - height, aim.mouseY - height / 2))
                            color: Theme.inverse
                            // Out of the pointer and back into it.
                            opacity: Math.max(0.0015, Math.min(1, come.value))
                            transform: Scale {
                                origin.x: aim.mouseX - lens.x
                                origin.y: aim.mouseY - lens.y
                                xScale: come.still(1)
                                yScale: xScale
                            }
                            clip: true

                            ShaderEffectSource {
                                sourceItem: picture.item
                                live: false
                                smooth: false
                                textureSize: picture.item?.sourceSize ?? Qt.size(0, 0)
                                readonly property real cell: Math.pow(2, zoom.value)
                                width: textureSize.width * cell
                                height: textureSize.height * cell
                                x: lens.width / 2 - (Math.floor(aim.mouseX / aim.width * textureSize.width) + 0.5) * cell
                                y: lens.height / 2 - (Math.floor(aim.mouseY / aim.height * textureSize.height) + 0.5) * cell
                                id: pixels
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: pixels.cell + 2
                                height: width
                                color: "transparent"
                                border.color: Theme.text
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -1
                                    color: "transparent"
                                    border.color: Theme.inverse
                                }
                            }
                            Rectangle {
                                anchors.fill: parent
                                color: "transparent"
                                border.color: Theme.dimmed
                            }
                        }
                    }
                }

                Item {
                    id: cursor
                    // The tip of the filled Material path is at (3, 21) on its 24-unit grid.
                    // Mirror around the tip at a screen edge so it stays on the pixel being picked.
                    readonly property real tipX: glyph.width / 8
                    readonly property real tipY: glyph.height * 7 / 8
                    visible: grow.value > 0.02
                    opacity: Math.min(1, grow.value)
                    x: aim.mouseX - tipX
                    y: aim.mouseY - tipY

                    transform: Scale {
                        origin.x: cursor.tipX
                        origin.y: cursor.tipY
                        xScale: (aim.mouseX > aim.width - glyph.width ? -1 : 1) * grow.still(1)
                        yScale: (aim.mouseY < glyph.height ? -1 : 1) * grow.still(1)
                    }

                    Icon {
                        id: glyph
                        path: Icons.colorize
                        layer.enabled: true
                        layer.effect: DockShadow {}
                    }
                }
            }
        }
    }
}
