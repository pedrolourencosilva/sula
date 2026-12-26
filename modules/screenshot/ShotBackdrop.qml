import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common.state

// The screen, frozen under the screenshot while it moves and while it is drawn on: not for how it looks, but so that both
// are smooth (FrozenScreen).
LazyLoader {
    active: Shot.still && !Screenshot.lending && Shot.screen !== null   // that of the selection stays, when there is one
    FrozenScreen {
        id: win
        screen: Shot.screen
        // Without the strip where the preview is: it is still there when the picture is taken, to be edited.
        strip: Shot.strip
        stripTop: Shot.atTop
        WlrLayershell.namespace: "sula-shot-backdrop"
        onDrawnChanged: if (drawn) Shot.backed = true
        Timer { interval: 200; running: !Shot.backed; onTriggered: Shot.backed = true }   // no picture: over the live screen
    }
}
