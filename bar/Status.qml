import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.common

// Network, Bluetooth, sound, battery, notifications and the control centre.
Row {
    id: status
    required property MenuHost menus

    // --- network ---
    Component { id: networkMenu; NetworkMenu {} }
    BarItem {
        id: networkItem
        readonly property var connectedDevices: Networking.devices.values.filter(d => d.connected)
        readonly property bool wired: connectedDevices.some(d => d.type === DeviceType.Wired)
        readonly property var wifi: connectedDevices.find(d => d.type === DeviceType.Wifi) ?? null
        readonly property var network: wifi?.networks.values.find(n => n.connected) ?? null

        icon: wired ? Icons.ethernet : wifi ? Icons.wifi : Icons.offline
        tooltip: wired ? "Wired"
            : network ? network.name + "  " + Math.round(network.signalStrength * 100) + "%"
            : wifi ? "Wi-Fi" : "Offline"
        active: status.menus.openItem === networkItem
        onLeftClicked: status.menus.toggle(networkItem, networkMenu)
    }

    // --- Bluetooth ---
    Component { id: bluetoothMenu; BluetoothMenu {} }
    BarItem {
        id: bluetoothItem
        readonly property var adapter: Bluetooth.defaultAdapter
        readonly property var connected: Bluetooth.devices.values.filter(d => d.connected)

        visible: adapter !== null
        icon: !adapter?.enabled ? Icons.bluetoothOff
            : connected.length > 0 ? Icons.bluetoothConnected : Icons.bluetooth
        tooltip: !adapter?.enabled ? "Bluetooth off"
            : connected.length > 0 ? connected.map(d => d.name).join("\n") : "Bluetooth"
        active: status.menus.openItem === bluetoothItem
        onLeftClicked: status.menus.toggle(bluetoothItem, bluetoothMenu)
        onMiddleClicked: {
            Cove.toggle(!adapter.enabled);
            adapter.enabled = !adapter.enabled;
        }
    }

    // --- sound ---
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
    Component { id: soundMenu; SoundMenu {} }
    BarItem {
        id: sound
        readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
        readonly property int volume: Math.round((audio?.volume ?? 0) * 100)

        icon: Icons.volume(audio?.volume ?? 0, audio?.muted ?? true)
        tooltip: "Volume " + volume + "%"
        active: status.menus.openItem === sound
        onLeftClicked: status.menus.toggle(sound, soundMenu)
        onMiddleClicked: {
            if (!audio) return;
            audio.muted = !audio.muted;
            if (!active) Levels.show("volume");   // its menu already shows it
            else if (!audio.muted) Cove.tap();
        }
        onScrolled: direction => {
            if (!audio) return;
            if (direction > 0) audio.muted = false;
            // Not cut down to 100% if it was already louder.
            audio.volume = direction > 0 ? Math.max(audio.volume, Math.min(1, audio.volume + 0.05)) : Math.max(0, audio.volume - 0.05);
            if (!active) Levels.show("volume");
            else Cove.level();
        }
    }

    // --- battery ---
    Component { id: batteryMenu; BatteryMenu {} }
    BarItem {
        id: batteryItem
        readonly property var battery: UPower.displayDevice
        readonly property int charge: Math.round((battery?.percentage ?? 0) * 100)
        readonly property bool charging: battery?.state === UPowerDeviceState.Charging
        // At 0, 25, 50, 75 and 100%. While charging it is drawn instead.
        readonly property var icons: ["􀛪", "􀛩", "􀺶", "􀺸", "􀛨"]

        text: !battery?.isPresent ? ""
             : (charging ? "" : icons[Math.round(charge / 25)] + "  ") + charge + "%"
        color: charge <= 15 && !charging ? Ink.of(this).alert : Ink.of(this).text
        active: status.menus.openItem === batteryItem
        onLeftClicked: status.menus.toggle(batteryItem, batteryMenu)

        lead: charging ? chargingIcon : null
        Component {
            id: chargingIcon
            ChargingBattery { charge: batteryItem.charge; color: batteryItem.color; height: Theme.barHeight }
        }
    }

    // --- notifications ---
    Component { id: noticeMenu; NoticeMenu { onChosen: menus.close() } }
    BarItem {
        id: noticeItem
        icon: Notices.quiet ? Icons.bellOff : Icons.bell
        color: Notices.all.length > 0 ? Ink.of(this).text : Ink.of(this).dimmed
        active: status.menus.openItem === noticeItem
        onLeftClicked: status.menus.toggle(noticeItem, noticeMenu)
    }

    // --- control centre ---
    // Not `status.menus`: in there, `status` is the one of the Loader that shows the menu.
    Component { id: controlMenu; ControlMenu { onChosen: menus.close() } }
    BarItem {
        id: control
        icon: Icons.widgets
        active: status.menus.openItem === control
        onLeftClicked: status.menus.toggle(control, controlMenu)
    }
    Connections {   // the shortcuts
        target: Menus
        function onAsked(name) {
            status.menus.answer(name, "network", networkItem, networkMenu);
            status.menus.answer(name, "control", control, controlMenu);
        }
    }
}
