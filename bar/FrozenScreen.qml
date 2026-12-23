import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common

// A picture of a screen, laid over it. The windows above it are as large as the screen and see-through, so Hyprland drew
// everything under them again at each of their frames: on a 4K screen 7.9 ms of GPU of the 8.3 there are at 120 Hz. This one
// is opaque and hides all that from it: 2.7 ms (measured 2026-12-23).
// An opaque window is black until it has the picture, which only comes to one that is shown: it waits past the corner of the screen
// with one pixel in it. It cannot grow there instead, Hyprland stretches the first picture for a frame.
PanelWindow {
    id: win
    property int strip: 0          // left out, at one edge
    property bool stripTop: false  // the one at the top
    property bool drawn: false     // it is in its place
    readonly property bool hasContent: view.hasContent
    color: "black"
    surfaceFormat.opaque: true
    anchors { top: true; left: true }
    implicitWidth: screen?.width ?? 1
    implicitHeight: (screen?.height ?? 1) - strip
    margins {
        left: win.drawn ? 0 : win.implicitWidth - 1
        top: win.drawn ? (win.stripTop ? win.strip : 0) : (win.screen?.height ?? 1) - 1
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    ScreencopyView {   // one picture, taken when it opens
        id: view
        y: win.stripTop ? -win.strip : 0
        width: win.screen?.width ?? 0
        height: win.screen?.height ?? 0
        captureSource: win.screen
        live: false
    }
    Connections {
        target: view.Window.window
        enabled: view.hasContent && !win.drawn
        function onFrameSwapped() { win.drawn = true; }
    }
}
