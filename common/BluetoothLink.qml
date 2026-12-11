pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

// Connects and pairs Bluetooth devices, one at a time, and looks for new ones.
// Here and not in the menu, so that closing it does not leave a pairing halfway.
Singleton {
    id: link

    property bool wanted: false   // the list of devices is showing
    property var device: null     // the one being connected or paired
    property var failed: null     // the last one that could not be

    // Searching gets in the way of connecting, so it waits.
    readonly property bool scanning: wanted && device === null
    property bool started: false  // the search going on is ours: other programs search too

    function open(target) {
        if (device?.pairing || joining.running) return;
        failed = null;
        device = target;
        if (target.paired) target.connect();
        else target.pair();
    }
    function finish(worked) {
        if (!worked) failed = device;
        device = null;
    }

    // Asking again too soon is ignored, so this also runs when the search starts or stops.
    function scan() {
        const adapter = Bluetooth.defaultAdapter;
        if (!adapter?.enabled) { started = false; return; }
        if (scanning && !adapter.discovering) { adapter.discovering = true; started = true; }
        else if (!scanning && started && adapter.discovering) { adapter.discovering = false; started = false; }
    }
    onScanningChanged: scan()
    onWantedChanged: {
        failed = null;
        // A device that went away in the middle never says that it failed.
        if (wanted && !device?.pairing && !joining.running && device?.state !== BluetoothDeviceState.Connecting) device = null;
    }
    Connections {
        target: Bluetooth.defaultAdapter
        function onDiscoveringChanged() { link.scan(); }
    }

    Connections {
        target: link.device
        function onPairingChanged() {
            if (link.device.pairing) return;
            if (!link.device.paired) { link.finish(false); return; }
            link.device.trusted = true;   // so that it can connect by itself from now on
            joining.running = true;
        }
        function onStateChanged() {
            if (link.device.pairing || joining.running || !link.device.paired) return;
            if (link.device.state === BluetoothDeviceState.Connected) link.finish(true);
            else if (link.device.state === BluetoothDeviceState.Disconnected) link.finish(false);
        }
    }
    // Pairing already counts as connected, and Quickshell refuses to connect twice, but
    // sound and the like still need it.
    Process {
        id: joining
        command: ["busctl", "--system", "--timeout=40", "call", "org.bluez",
            link.device?.dbusPath ?? "", "org.bluez.Device1", "Connect"]
        onExited: code => link.finish(code === 0)
    }
}
