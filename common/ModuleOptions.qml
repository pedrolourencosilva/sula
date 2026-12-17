pragma Singleton
import QtQuick
import Quickshell

// Preferences are shared across outputs and survive a module being removed.
Singleton {
    readonly property bool ready: file.ready && MediaOptions.ready
    readonly property bool saving: file.saving || MediaOptions.saving
    readonly property string error: file.error || MediaOptions.error

    readonly property bool showArtist: MediaOptions.showArtist
    readonly property bool showDate: choice("showDate")
    readonly property bool twelveHour: choice("twelveHour")
    readonly property bool showWifiName: choice("showWifiName")
    readonly property bool showVolumeNumber: choice("showVolumeNumber")
    readonly property bool showBatteryPercentage: choice("showBatteryPercentage")
    readonly property bool showMemory: choice("showMemory")
    readonly property bool showCpu: choice("showCpu")
    readonly property bool showGpu: choice("showGpu")
    readonly property bool showTemperature: choice("showTemperature")

    readonly property var defaults: Object.freeze({
        showDate: true,
        twelveHour: false,
        showWifiName: false,
        showVolumeNumber: false,
        showBatteryPercentage: true,
        showMemory: true,
        showCpu: false,
        showGpu: false,
        showTemperature: true
    })

    function choice(name) {
        const value = file.current[name];
        return typeof value === "boolean" ? value : defaults[name];
    }

    function set(name, value) {
        if (typeof value !== "boolean") return false;
        if (name === "showArtist") return MediaOptions.set(name, value);
        return Object.prototype.hasOwnProperty.call(defaults, name) && file.save({ [name]: value });
    }

    function reset(name) {
        if (name === "showArtist") return MediaOptions.reset();
        return Object.prototype.hasOwnProperty.call(defaults, name) && file.save({ [name]: undefined });
    }

    ChoicesFile {
        id: file
        path: Quickshell.env("HOME") + "/.config/kyma/module-options.json"
        blockLoading: false
    }
}
