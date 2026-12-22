import QtQuick
import Quickshell.Bluetooth
import qs.common

// Bluetooth in the bar.
BarItem {
    id: item
    required property MenuHost menus

Component { id: bluetoothMenu; BluetoothMenu {} }

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var connected: Bluetooth.devices.values.filter(d => d.connected)

    visible: adapter !== null
    icon: !adapter?.enabled ? Icons.bluetoothOff
        : connected.length > 0 ? Icons.bluetoothConnected : Icons.bluetooth
    tooltip: !adapter?.enabled ? "Bluetooth off"
        : connected.length > 0 ? connected.map(d => d.name).join("\n") : "Bluetooth"
    active: item.menus.openItem === item
    onLeftPressed: item.menus.prepare(item, bluetoothMenu)
    onLeftClicked: item.menus.toggle(item, bluetoothMenu)
    onMiddleClicked: {
        Cove.toggle(!adapter.enabled);
        adapter.enabled = !adapter.enabled;
    }
}
