pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common.options

// Night light, through hyprsunset: on, off or by the time of the sun.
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
    readonly property string error: state.failure || (mode === "night" ? Sun.error : "")
    // At night, a choice by hand in the control centre holds until the next sunset or sunrise, also across a restart; then the
    // schedule goes on. A later boundary than the one kept means that it is over.
    readonly property var held: {
        const kept = Options.stored("nightLightHeld");
        return mode === "night" && kept && Sun.known && Math.abs(Sun.boundary - kept.until) < 600000 ? kept : null;
    }
    readonly property bool warm: mode === "always" || (mode === "night" && (held ? held.warm : Sun.night))
    property int shown: 0   // kelvin, while its slider is held
    readonly property bool nightActive: mode === "night" && Sun.night
    readonly property var nextBoundary: mode === "night" ? Sun.boundary : null

    function setMode(value) {
        return Options.valid("nightLightMode", value) && Options.commit({ nightLightMode: value, nightLightHeld: undefined });
    }
    // On or off now. With no schedule, or one that cannot tell the time of the sun, it is the mode itself.
    function toggle() {
        const next = !warm;
        if (mode !== "night" || !Sun.known || Sun.boundary === null) return setMode(next ? "always" : "off");
        return Options.commit({ nightLightHeld: next === Sun.night ? undefined : { warm: next, until: Sun.boundary } });
    }
    function resetMode() { return Options.unset("nightLightMode"); }
    function setTemperature(kelvin) { return Options.set("nightLightTemperature", kelvin); }
    function resetTemperature() { return Options.unset("nightLightTemperature"); }

    function refresh() {
        if (busy) return false;
        state.failure = "";
        if (mode === "night") Sun.restart();
        state.attempted = undefined;
        if (!daemon.running) probe.running = true;
        else schedule();
        return true;
    }

    QtObject {
        id: state
        readonly property string helper: Quickshell.shellPath("scripts/night-light")
        readonly property var desired: root.shown || (root.warm ? root.temperature : null)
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
        fade.stop();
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

    // Hyprland fades to the new colours in half a second, but drops them at once when hyprsunset goes: it stays until the end.
    Timer {
        id: fade
        interval: 700
        onTriggered: if (state.connected && state.desired === null) root.stop()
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
            fade.stop();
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
        environment: ({ HYPRLAND_INSTANCE_SIGNATURE: "sula_nightlight" })
        stdout: StdioCollector { id: reply }
        onExited: (code, status) => {
            if (state.connected && code === 0 && status === 0 && reply.text.trim() === "ok") {
                state.applied = state.inFlight;
                if (state.inFlight === null) fade.restart();
            } else if (state.connected) {
                state.failure = "ipc";
                root.stop();
            }
            root.schedule();
        }
    }
}
