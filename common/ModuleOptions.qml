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
    readonly property bool fahrenheit: choice("fahrenheit")   // the weather only
    readonly property bool showWifiName: choice("showWifiName")
    readonly property bool showVolumeNumber: choice("showVolumeNumber")
    readonly property bool showBatteryPercentage: choice("showBatteryPercentage")
    readonly property bool showMemory: choice("showMemory")
    readonly property bool showCpu: choice("showCpu")
    readonly property bool showGpu: choice("showGpu")
    readonly property bool showTemperature: choice("showTemperature")

    readonly property var statsAvailable: Object.freeze({
        showMemory: true,
        showCpu: true,
        showGpu: Sensors.gpuAvailable,
        showTemperature: Sensors.temperatureAvailable
    })
    readonly property var statsShown: {
        const selected = availableStats();
        if (!Object.values(selected).some(Boolean)) selected.showMemory = true;
        return Object.freeze(selected);
    }

    // Load one subscription per visible stats module. Destroy it when hidden.
    readonly property Component statsSubscription: Component {
        QtObject {
            readonly property bool cpu: statsShown.showCpu
            readonly property bool gpu: statsShown.showGpu
            property var releaseCpu: null
            property var releaseGpu: null

            function update() {
                if (cpu && !releaseCpu) releaseCpu = Sensors.acquire("cpu");
                if (!cpu && releaseCpu) {
                    releaseCpu();
                    releaseCpu = null;
                }
                if (gpu && !releaseGpu) releaseGpu = Sensors.acquire("gpu");
                if (!gpu && releaseGpu) {
                    releaseGpu();
                    releaseGpu = null;
                }
            }

            onCpuChanged: update()
            onGpuChanged: update()
            Component.onCompleted: update()
            Component.onDestruction: {
                if (releaseCpu) releaseCpu();
                if (releaseGpu) releaseGpu();
            }
        }
    }

    readonly property var defaults: Object.freeze({
        showDate: true,
        twelveHour: false,
        fahrenheit: Qt.locale().measurementSystem === Locale.ImperialUSSystem,   // as the region of the system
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

    function availableStats(changedName, changedValue) {
        const selected = {};
        for (const name of Object.keys(statsAvailable))
            selected[name] = statsAvailable[name] && (name === changedName ? changedValue : choice(name));
        return selected;
    }

    function saveChoice(name, value) {
        if (!Object.prototype.hasOwnProperty.call(defaults, name)) return false;
        if (statsShown[name] && !(value ?? defaults[name])
                && !Object.values(availableStats(name, false)).some(Boolean)) return false;
        return file.save({ [name]: value });
    }

    function set(name, value) {
        if (typeof value !== "boolean") return false;
        if (name === "showArtist") return MediaOptions.set(name, value);
        return saveChoice(name, value);
    }

    function reset(name) {
        if (name === "showArtist") return MediaOptions.reset();
        return saveChoice(name, undefined);
    }

    ChoicesFile {
        id: file
        path: Quickshell.env("HOME") + "/.config/sula/module-options.json"
        blockLoading: false
    }
}
