import QtQuick
import Quickshell.Bluetooth
import qs.common
import qs.modules.menus
import qs.services
import qs.common.state

// Bluetooth in the bar.
BarItem {
    id: item
    required property MenuHost menus

Component { id: bluetoothMenu; BluetoothMenu {} }

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var connected: Bluetooth.devices.values.filter(d => d.connected)

    visible: adapter !== null
    icon: !BluetoothLink.powered ? Icons.bluetoothOff
        : connected.length > 0 ? Icons.bluetoothConnected : Icons.bluetooth
    iconTrim: !BluetoothLink.powered ? 1 : connected.length > 0 ? 2 : 4.5
    tooltip: BluetoothLink.powered ? connected.map(d => d.name).join("\n") : ""
    active: item.menus.openItem === item
    onLeftPressed: item.menus.prepare(item, bluetoothMenu)
    onLeftClicked: item.menus.toggle(item, bluetoothMenu)
    onMiddleClicked: {
        Cove.toggle(!BluetoothLink.powered);
        BluetoothLink.power(!BluetoothLink.powered);
    }
    Connections {   // from the launcher
        target: Menus
        function onAsked(name) { item.menus.answer(name, "bluetooth", item, bluetoothMenu); }
    }
}
