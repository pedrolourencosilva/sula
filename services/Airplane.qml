pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking

// Airplane mode: all the radios off. What was on comes back with it.
// Turning one of them on by hand ends it.
Singleton {
    id: airplane
    readonly property bool on: before.length > 0
    property var before: []   // "on", and the radios to turn back on

    function set(wanted) {
        if (wanted === on) return;
        if (wanted) {
            const radios = ["on"];
            if (Networking.wifiEnabled) radios.push("wifi");
            if (Bluetooth.defaultAdapter?.enabled) radios.push("bluetooth");
            keep(radios);
            Networking.wifiEnabled = false;
            if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = false;
            Quickshell.execDetached(["nmcli", "radio", "wwan", "off"]);
            return;
        }
        const radios = before;
        keep([]);
        if (radios.includes("wifi")) Networking.wifiEnabled = true;
        if (radios.includes("bluetooth") && Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = true;
        Quickshell.execDetached(["nmcli", "radio", "wwan", "on"]);
    }
    function keep(radios) {
        before = radios;
        saved.setText(radios.join(" ") + "\n");
    }

    FileView {   // it outlives a restart, as the radios stay off
        id: saved
        path: Quickshell.env("HOME") + "/.config/sula/airplane"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: before = saved.text().trim().split(" ").filter(r => r)

    Connections {
        target: Networking
        function onWifiEnabledChanged() { if (Networking.wifiEnabled && airplane.on) airplane.keep([]); }
    }
    Connections {
        target: Bluetooth.defaultAdapter
        function onEnabledChanged() { if (Bluetooth.defaultAdapter?.enabled && airplane.on) airplane.keep([]); }
    }
}
