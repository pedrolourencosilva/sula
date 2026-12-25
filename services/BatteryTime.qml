pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

// How long the battery lasts, or takes to fill: for its menu and its label in the bar.
Singleton {
    readonly property var battery: UPower.displayDevice
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging
    readonly property bool draining: battery?.state === UPowerDeviceState.Discharging
    readonly property real seconds: (charging ? battery.timeToFull : draining ? battery.timeToEmpty : 0) ?? 0
    readonly property string text: seconds > 0 ? duration(seconds) + (charging ? " to full" : " left") : ""   // "" when it is not known

    function duration(seconds) {
        const minutes = Math.round(seconds / 60);
        const h = Math.floor(minutes / 60), m = minutes % 60;
        return h === 0 ? m + " min" : m === 0 ? h + " h" : h + " h " + m + " min";
    }
}
