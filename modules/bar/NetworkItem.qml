import QtQuick
import Quickshell.Networking
import qs.common
import qs.modules.menus
import qs.common.options
import qs.common.state

// The network in use, in the bar.
BarItem {
    id: item
    required property MenuHost menus

Component { id: networkMenu; NetworkMenu {} }

    readonly property var connectedDevices: Networking.devices.values.filter(d => d.connected)
    readonly property bool wired: connectedDevices.some(d => d.type === DeviceType.Wired)
    readonly property var wifi: connectedDevices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var network: wifi?.networks.values.find(n => n.connected) ?? null

    icon: wired ? Icons.ethernet : wifi ? Icons.wifi : Icons.offline
    iconTrim: wired ? 2.7 : 0
    named: true
    limit: 110
    text: ModuleOptions.showWifiName && !wired && network ? network.name : ""
    tooltip: wired || !network ? ""
        : (text !== "" && !upright ? "Signal" : network.name) + "  " + Math.round(network.signalStrength * 100) + "%"
    active: item.menus.openItem === item
    onLeftPressed: item.menus.prepare(item, networkMenu)
    onLeftClicked: item.menus.toggle(item, networkMenu)
    Connections {   // the shortcut
        target: Menus
        function onAsked(name) { item.menus.answer(name, "network", item, networkMenu); }
    }
}
