pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Whether the computer is being kept from dimming, locking and suspending by itself.
// The bar holds the inhibitor, which needs a window.
Singleton {
    id: awake
    property bool on: false   // until it is turned off, or the computer restarts
    // Music keeps it awake too, as video does by itself: hypridle knows nothing of players.
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)

    function set(wanted) {
        on = wanted;
        saved.setText(wanted ? "on\n" : "\n");
    }
    FileView {   // it outlives a restart of sula; the folder goes with the session
        id: saved
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/sula-awake"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: on = saved.text().trim() === "on"
}
