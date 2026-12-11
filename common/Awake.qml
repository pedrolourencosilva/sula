pragma Singleton
import Quickshell

// Whether the computer is being kept from dimming, locking and suspending by itself.
// The bar holds the inhibitor, which needs a window.
Singleton {
    property bool on: false
}
