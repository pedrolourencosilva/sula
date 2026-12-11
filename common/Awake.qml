pragma Singleton
import Quickshell
import Quickshell.Services.Mpris

// Whether the computer is being kept from dimming, locking and suspending by itself.
// The bar holds the inhibitor, which needs a window.
Singleton {
    property bool on: false
    // Music keeps it awake too, as video does by itself: hypridle knows nothing of players.
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
}
