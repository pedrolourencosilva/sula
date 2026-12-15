import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common

Scope {
    id: picker
    property bool open: false
    property bool sampling: false

    function toggle() {
        if (!sampling) open = !open;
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
                WlrLayershell.namespace: "kyma-color-picker"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

                ClickGuard {}

                MouseArea {
                    id: aim
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.BlankCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) picker.toggle();
                        else picker.pick(overlay.modelData.name, mouse.x / width, mouse.y / height);
                    }
                }

                Item {
                    focus: true
                    Keys.onEscapePressed: picker.toggle()
                }

                Item {
                    id: cursor
                    // The tip of the filled Material path is at (3, 21) on its 24-unit grid.
                    // Mirror around the tip at a screen edge so it stays on the pixel being picked.
                    readonly property real tipX: glyph.width / 8
                    readonly property real tipY: glyph.height * 7 / 8
                    visible: aim.containsMouse && !picker.sampling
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
