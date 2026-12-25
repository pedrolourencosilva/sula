pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking

// NetworkManager saves a Wi-Fi network before it knows whether the password is right. Left there, a
// wrong one is tried first at the next click, and the field to write another takes seconds to open.
// So a network that was not saved is forgotten when its password is refused. One that was already
// saved, or has connected since, is never touched. Here and not in the menu, which may close first.
Singleton {
    id: root
    property var network: null   // the last one a password was written for, until it connects

    // Before connecting with a password.
    function trying(candidate) {
        if (!candidate.known) network = candidate;
        else if (candidate !== network) network = null;
    }
    function refused(reason) {
        return reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout;
    }

    Connections {
        target: root.network
        function onConnectionFailed(reason) { if (root.refused(reason)) root.network.forget(); }
        function onStateChanged() { if (root.network.state === ConnectionState.Connected) root.network = null; }
    }
}
