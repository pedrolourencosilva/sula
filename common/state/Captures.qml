pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// When a window may be captured. Up to 0.57.2, Hyprland gives no answer when asked for the picture of a window that has just closed, and
// ends the shell for it ("invalid object"); after that it says the capture failed (its commit f60ccba). sula hears of a close some ms late,
// and windows often close together: with one gone, no window is asked for until a moment passes with no other leaving.
Singleton {
    readonly property bool calm: !leaving.running
    Timer { id: leaving; interval: 300 }
    function leave() { leaving.restart(); }   // sula itself is about to ask a window to close
    Connections { target: ToplevelManager.toplevels; function onObjectRemovedPre() { leaving.restart(); } }
    Connections { target: Hyprland; function onRawEvent(event) { if (event.name === "closewindow") leaving.restart(); } }
}
