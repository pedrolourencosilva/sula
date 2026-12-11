pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Which level is on show after a key or the wheel changed it, and on which screen.
// The change itself is made by others; this only shows it.
Singleton {
    id: levels
    property string kind: ""         // "volume", "microphone" or "brightness"
    property string screenName: ""   // "" = nothing on show

    function show(what) {
        kind = what;
        screenName = Hyprland.focusedMonitor?.name ?? "";
        hide.restart();
    }
    Timer { id: hide; interval: Theme.levelTime; onTriggered: levels.screenName = "" }
}
