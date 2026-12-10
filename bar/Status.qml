import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.common

// Network, sound and battery.
Row {
    id: status

    function run(...command) { Quickshell.execDetached(["serpantinum", ...command]); }

    // --- network ---
    BarItem {
        readonly property var connectedDevices: Networking.devices.values.filter(d => d.connected)
        readonly property bool wired: connectedDevices.some(d => d.type === DeviceType.Wired)
        readonly property var wifi: connectedDevices.find(d => d.type === DeviceType.Wifi) ?? null
        readonly property var network: wifi?.networks.values.find(n => n.connected) ?? null

        fontSize: 14
        text: wired ? "􀤆" : wifi ? "􀙇" : "􀙈"
        tooltip: wired ? "Wired"
            : network ? network.name + "  " + Math.round(network.signalStrength * 100) + "%"
            : wifi ? "Wi-Fi" : "Offline"
        onLeftClicked: status.run("msg", "toggle", "network")
    }

    // --- sound ---
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
    BarItem {
        readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
        readonly property int volume: Math.round((audio?.volume ?? 0) * 100)
        readonly property var icons: ["􀊡", "􀊥", "􀊧", "􀊩"]

        fontSize: 14
        text: !audio || audio.muted ? "􀊣" : icons[Math.min(3, Math.floor(volume / 25))]
        tooltip: "Volume " + volume + "%"
        onLeftClicked: status.run("volume", "mute-toggle")
        onRightClicked: status.run("msg", "toggle", "volume", "outputs")
        onScrolled: direction => status.run("volume", direction > 0 ? "raise" : "lower")
    }

    // --- battery ---
    BarItem {
        readonly property var battery: UPower.displayDevice
        readonly property int charge: Math.round((battery?.percentage ?? 0) * 100)
        readonly property bool charging: battery?.state === UPowerDeviceState.Charging
        readonly property var icons: ["􀛪", "􀛩", "􀺶", "􀺸", "􀛨"]

        text: !battery?.isPresent ? ""
             : (charging ? "􀢋" : icons[Math.min(4, Math.floor(charge / 20))]) + "  " + charge + "%"
        color: charge <= 15 && !charging ? Theme.alert : Theme.text
        onLeftClicked: status.run("msg", "toggle", "system")
    }
}
