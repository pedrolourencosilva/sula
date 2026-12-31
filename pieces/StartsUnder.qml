import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common.state

// The layer of a window that is always there (the bar, the dock). Hyprland hides those over a full screen window only as it
// becomes full screen: one that opens later shows on top of it. So it opens under the windows, and comes up once
// there is no full screen window on its screen. Then it stays: Hyprland does the rest.
Scope {
    id: starts
    required property var screen
    property bool known: false   // made later, with the windows known: over them at once
    property bool up: false
    Component.onCompleted: if (known && !Notices.fullscreenOn(screen)) up = true
    readonly property int layer: up ? WlrLayer.Top : WlrLayer.Bottom
    // Not at once: the windows are not known as it starts
    Timer { interval: 400; running: !starts.up && !Notices.fullscreenOn(starts.screen); onTriggered: starts.up = true }
}
