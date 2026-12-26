import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.common.options
import qs.pieces

// The colour picker: a glass over the frozen screens, and the colour under the pointer copied with a click.
Scope {
    id: picker
    property bool open: false
    property bool sampling: false

    function toggle() {
        if (!sampling) open = !open;
    }

    signal zoomed(int steps)   // with the keys: the screen under the pointer may not be the one that has the keyboard

    // That the wheel zooms is told until it is used once, and each time only for a moment.
    property bool telling: false
    onOpenChanged: telling = open && !Options.zoomKnown
    Timer { interval: 4000; running: picker.telling; onTriggered: picker.telling = false }
    function used() {
        telling = false;
        if (!Options.zoomKnown) Options.set("zoomKnown", true);
    }

    function pick(name, x, y) {
        if (sampling) return;
        sampling = true;
        sample.command = [Quickshell.shellDir + "/scripts/pick-color", name, String(x), String(y)];
        sampleDelay.start();
    }

    // Let the glyph clear before grim reads the pixel. Keep the input layer in place
    // during the capture so the window underneath does not gain hover in between.
    Timer { id: sampleDelay; interval: 100; onTriggered: sample.running = true }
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
        active: picker.open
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
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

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

                // Clear the eyedropper before freezing this output, once per zoom session.
                Timer {
                    interval: 100
                    running: aim.level > 0 && !picture.active && !picker.sampling && hint.opacity === 0
                    onTriggered: picture.active = true
                }
                Timer {
                    interval: 2000
                    running: picture.active && !aim.ready
                    onTriggered: aim.level = 0
                }
                Spring {
                    id: zoom
                    target: aim.ready ? aim.level : 0
                    onValueChanged: if (value === 0 && !aim.level) picture.active = false
                }

                MouseArea {
                    id: aim
                    property real level: 0
                    readonly property bool ready: picture.item?.hasContent ?? false
                    readonly property bool waiting: level > 0 && !ready
                    onLevelChanged: if (!level && !zoom.value) picture.active = false
                    onExited: if (!picker.sampling) level = 0
                    onWheel: wheel => zoomBy(wheel.angleDelta.y / 120)
                    function zoomBy(steps) {
                        if (picker.sampling || steps === 0) return;
                        const to = Math.max(0, Math.min(4, level + steps));
                        if (to !== level) picker.used();   // turned the other way it does nothing: not learnt yet
                        level = to;
                    }
                    Connections { target: picker; function onZoomed(steps) { if (aim.containsMouse) aim.zoomBy(steps); } }
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.BlankCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) picker.toggle();
                        else if (!waiting) picker.pick(overlay.modelData.name, mouse.x / width, mouse.y / height);
                    }
                }

                Item {
                    focus: true
                    Keys.onEscapePressed: picker.toggle()
                    Keys.onPressed: e => {
                        if (e.text === "+" || e.key === Qt.Key_Equal) picker.zoomed(1);
                        else if (e.text === "-") picker.zoomed(-1);
                    }
                }

                Loader {
                    active: aim.ready && !picker.sampling
                    anchors.fill: parent
                    sourceComponent: Item {
                        // Cache the frozen frame once. Move only the clipped texture under the lens.
                        Rectangle {
                            id: lens
                            width: Theme.switcherCell
                            height: width
                            x: aim.mouseX + width + Theme.iconSize <= parent.width
                                ? aim.mouseX + Theme.iconSize : aim.mouseX - width - Theme.iconSize
                            y: Math.max(0, Math.min(parent.height - height, aim.mouseY - height / 2))
                            color: Theme.inverse
                            opacity: Math.min(1, zoom.value)
                            scale: opacity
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

                PopupGlass {   // beside the eyedropper, on the side of the lens; off before the picture of the zoom is taken
                    id: hint
                    readonly property bool wanted: picker.telling && aim.containsMouse && !picker.sampling && aim.level === 0
                    width: words.implicitWidth + 20
                    height: words.implicitHeight + 12
                    radius: 9
                    tint: BarTone.panel
                    screen: overlay.modelData
                    place: Qt.point(x, y)
                    x: aim.mouseX + 2 * Theme.iconSize + width <= parent.width ? aim.mouseX + 2 * Theme.iconSize : aim.mouseX - width - Theme.iconSize
                    y: Math.max(0, Math.min(parent.height - height, aim.mouseY - height / 2))
                    visible: picker.telling || opacity > 0
                    opacity: come.value < 0.01 ? 0 : Math.min(1, come.value)
                    QuickSpring { id: come; quick: aim.level > 0 || picker.sampling; target: hint.wanted && hint.ready ? 1 : 0 }
                    Label { id: words; anchors.centerIn: parent; text: "Scroll to zoom" }
                }

                Item {
                    id: cursor
                    // The tip of the filled Material path is at (3, 21) on its 24-unit grid.
                    // Mirror around the tip at a screen edge so it stays on the pixel being picked.
                    readonly property real tipX: glyph.width / 8
                    readonly property real tipY: glyph.height * 7 / 8
                    visible: aim.containsMouse && !picker.sampling && !aim.waiting
                    x: aim.mouseX - tipX
                    y: aim.mouseY - tipY

                    transform: Scale {
                        origin.x: cursor.tipX
                        origin.y: cursor.tipY
                        xScale: aim.mouseX > aim.width - glyph.width ? -1 : 1
                        yScale: aim.mouseY < glyph.height ? -1 : 1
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
