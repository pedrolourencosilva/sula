pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.common
import qs.services

// Preferences are shared across outputs and survive a module being removed.
Singleton {
    id: options
    readonly property bool ready: file.ready && MediaOptions.ready
    readonly property bool saving: file.saving || MediaOptions.saving
    readonly property string error: file.error || MediaOptions.error

    readonly property bool showArtist: MediaOptions.showArtist
    readonly property bool distroLogo: choice("distroLogo")   // in place of the mark
    readonly property bool allWorkspaces: choice("allWorkspaces")   // those of the other displays too
    readonly property bool emptyWorkspaces: choice("emptyWorkspaces")   // the ones not open too
    readonly property int workspaceCount: choice("workspaceCount")   // how many of them at least
    readonly property bool workspaceNumbers: choice("workspaceNumbers")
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

    // What the menu of each module has (ModuleMenu), and the search. `words`: what else they are looked for by.
    // `count`: a number in the same line, from `least` to `most`, there while it is on.
    readonly property var items: ({
        mark: Distro.logo !== "" ? [{ icon: Icons.computer, name: "Distro logo", option: "distroLogo", words: "distribution linux os system icon symbol start menu" }] : [],
        workspaces: [...(Hyprland.monitors.values.length > 1
                ? [{ icon: Icons.computer, name: "All displays", option: "allWorkspaces", words: "workspaces monitor monitors screen screens every other" }] : []),
            { icon: Icons.text, name: "Numbers", option: "workspaceNumbers", words: "workspaces workspace number labels digits dots" },
            { icon: Icons.eye, name: "Empty workspaces", option: "emptyWorkspaces", words: "unoccupied unused always every minimum number count amount",
              count: { option: "workspaceCount", least: 1, most: 10 } }],
        media: [{ icon: Icons.text, name: "Artist with the song", option: "showArtist", words: "song music track title" }],
        clock: [{ icon: Icons.calculate, name: "Date", option: "showDate", words: "show day clock" },
            { icon: Icons.sleep, name: "12-hour clock", option: "twelveHour", words: "24-hour 24 hour time format am pm" }],
        weather: [{ icon: Icons.temperature, name: "Fahrenheit", option: "fahrenheit", words: "celsius temperature units degrees" }],
        stats: [{ icon: Icons.widgets, name: "Memory", option: "showMemory", words: "ram usage" }, { icon: Icons.cpu, name: "CPU", option: "showCpu", words: "processor usage" },
            ...(statsAvailable.showGpu ? [{ icon: Icons.gpu, name: "GPU", option: "showGpu", words: "graphics usage" }] : []),
            ...(statsAvailable.showTemperature ? [{ icon: Icons.temperature, name: "Temperature", option: "showTemperature", words: "heat cpu degrees" }] : [])],
        network: [{ icon: Icons.text, name: "Wi-Fi name", option: "showWifiName", words: "wifi ssid network" }],
        sound: [{ icon: Icons.text, name: "Volume number", option: "showVolumeNumber", words: "volume percentage percent level" }],
        battery: [{ icon: Icons.text, name: "Percentage", option: "showBatteryPercentage", words: "battery percent number charge level" }]
    })
    function isOn(option) { return option in statsAvailable ? statsShown[option] : options[option]; }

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
        distroLogo: false,
        allWorkspaces: false,
        emptyWorkspaces: false,
        workspaceCount: 10,
        workspaceNumbers: false,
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
        return valid(name, value) ? value : defaults[name];
    }

    function valid(name, value) {
        return name === "workspaceCount" ? Number.isInteger(value) && value >= 1 && value <= 10 : typeof value === "boolean";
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
        if (!valid(name, value)) return false;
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
