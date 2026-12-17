pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string mode: Options.stored("nightLightMode") ?? "off"
    readonly property bool modeSet: Options.isSet("nightLightMode")
    readonly property int temperature: Options.stored("nightLightTemperature") ?? 4500
    readonly property bool ready: state.checked
    readonly property bool available: ready && state.supported && error !== "external"
    readonly property bool owned: state.connected
    readonly property bool busy: probe.running || state.starting || state.stopping || ipc.running
    readonly property var appliedTemperature: state.applied
    readonly property string error: state.failure || solarState.error
    readonly property bool nightActive: solarState.night
    readonly property var nextBoundary: solarState.boundary

    function setMode(value) { return Options.set("nightLightMode", value); }
    function resetMode() { return Options.unset("nightLightMode"); }
    function setTemperature(kelvin) { return Options.set("nightLightTemperature", kelvin); }
    function resetTemperature() { return Options.unset("nightLightTemperature"); }

    function refresh() {
        if (busy) return false;
        state.failure = "";
        if (mode === "night" && solarState.workerKey === "") restartSolar();
        state.attempted = undefined;
        if (!daemon.running) probe.running = true;
        else schedule();
        return true;
    }

    QtObject {
        id: state
        readonly property string helper: Quickshell.shellPath("scripts/night-light")
        readonly property var desired: root.mode === "always"
            || (root.mode === "night" && solarState.night) ? root.temperature : null
        property var attempted: undefined
        property var applied: null
        property var inFlight: null
        property bool checked: false
        property bool supported: false
        property bool connected: false
        property bool starting: false
        property bool stopping: false
        property string failure: ""
        onDesiredChanged: root.schedule()
    }

    QtObject {
        id: solarState
        readonly property string key: root.mode === "night"
            ? JSON.stringify(Options.stored("nightLightLocation") ?? null) : ""
        property string workerKey: ""
        property bool stopping: false
        property bool night: false
        property var boundary: null
        property string error: ""
        onKeyChanged: Qt.callLater(root.restartSolar)
    }

    function restartSolar() {
        if (solarState.workerKey === solarState.key) return;
        solarState.error = "";
        solarState.boundary = null;
        if (solarState.key === "") solarState.night = false;
        if (solarState.workerKey !== "") {
            solarState.stopping = true;
            solar.running = false;
        } else if (solarState.key !== "") {
            solarState.workerKey = solarState.key;
            solar.command = ["bash", "-c", 'exec python3 "$@"', "night-light-solar",
                Quickshell.shellPath("scripts/night-light-solar"), solarState.key];
            solar.running = true;
        }
    }

    Process {
        id: solar
        stdout: SplitParser {
            onRead: line => {
                if (solarState.stopping || solarState.workerKey !== solarState.key) return;
                const result = JSON.parse(line);
                solarState.night = result.night;
                solarState.boundary = result.next === null ? null : result.next * 1000;
                solarState.error = result.error;
            }
        }
        onExited: {
            const replaced = solarState.stopping || solarState.workerKey !== solarState.key;
            solarState.stopping = false;
            solarState.workerKey = "";
            if (!replaced || solarState.key === "") solarState.night = false;
            solarState.boundary = null;
            solarState.error = replaced ? "" : "schedule";
            if (replaced) Qt.callLater(root.restartSolar);
        }
    }

    Connections {
        target: SettingsApply
        function onReadyChanged() { root.schedule(); }
        function onGenerationChanged() {
            if (state.connected) state.attempted = undefined;
            root.schedule();
        }
    }

    Component.onCompleted: schedule()

    function schedule() { Qt.callLater(apply); }

    function apply() {
        if (!SettingsApply.ready || busy || state.desired === state.attempted) return;
        state.attempted = state.desired;
        if (state.desired === null && !daemon.running) return;
        state.failure = "";
        if (!daemon.running) {
            state.starting = true;
            deadline.restart();
            daemon.running = true;
            return;
        }
        state.inFlight = state.desired;
        ipc.command = ["timeout", "-k", "1", "2", "hyprctl", "hyprsunset"].concat(
            state.inFlight === null ? ["identity"] : ["temperature", String(state.inFlight)]);
        ipc.running = true;
    }

    function stop() {
        state.stopping = true;
        deadline.restart();
        daemon.running = false;
    }

    function recordStatus(code, fallback) {
        state.checked = true;
        state.supported = code !== 10 && code !== 11;
        state.failure = ({ 10: "missing", 11: "session", 12: "external" })[code] ?? fallback;
    }

    Timer {
        id: deadline
        interval: 4500
        onTriggered: {
            if (state.starting) state.failure = "daemon";
            daemon.signal(9);
        }
    }

    Process {
        id: probe
        command: ["bash", state.helper, "probe"]
        onExited: (code, status) => {
            root.recordStatus(code, status === 0 && code === 0 ? "" : "probe");
            root.schedule();
        }
    }

    Process {
        id: daemon
        command: ["bash", state.helper, "start"]
        environment: ({ NO_COLOR: "1" })
        stdout: SplitParser {
            onRead: line => {
                if (!state.starting || !line.includes("hyprsunset socket started at ")) return;
                deadline.stop();
                state.starting = false;
                state.connected = true;
                state.checked = true;
                state.supported = true;
                state.attempted = undefined;
                root.schedule();
            }
        }
        onExited: (code, status) => {
            deadline.stop();
            if (!state.stopping) {
                root.recordStatus(status === 0 ? code : -1, "daemon");
                state.attempted = state.desired;
            }
            state.starting = false;
            state.stopping = false;
            state.connected = false;
            state.applied = null;
            root.schedule();
        }
    }

    Process {
        id: ipc
        environment: ({ HYPRLAND_INSTANCE_SIGNATURE: "kyma_nightlight" })
        stdout: StdioCollector { id: reply }
        onExited: (code, status) => {
            if (state.connected && code === 0 && status === 0 && reply.text.trim() === "ok") {
                state.applied = state.inFlight;
                if (state.inFlight === null) root.stop();
            } else if (state.connected) {
                state.failure = "ipc";
                root.stop();
            }
            root.schedule();
        }
    }
}
