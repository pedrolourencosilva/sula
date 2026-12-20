pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: idle

    // Seconds for the next daemon start. Zero disables a listener.
    readonly property bool ready: state !== undefined
    readonly property bool configured: ready && state !== null
    readonly property int dim: configured ? state[0] : 150
    readonly property int lock: configured ? state[1] : 300
    readonly property int screenOff: configured ? state[2] : 450
    readonly property int sleep: configured ? state[3] : 600
    readonly property bool busy: helper.running
    property string error: ""
    property var state: undefined

    function request(args) {
        if (busy) return "busy";
        error = "";
        helper.command = [Quickshell.shellDir + "/scripts/idle-config"].concat(args);
        helper.running = true;
        return "";
    }

    function refresh() { return request(["get"]); }
    function reset() { return request(["reset"]); }
    // The Settings page can only edit a previously opted-in configuration.
    function update(dim, lock, off, sleep) {
        if (!configured || error) return "unmanaged";
        return request(["update", dim, lock, off, sleep]);
    }
    function set(dimSeconds, lockSeconds, offSeconds, sleepSeconds) {
        const times = [dimSeconds, lockSeconds, offSeconds, sleepSeconds];
        let last = 0;
        for (const t of times) {
            if (!Number.isInteger(t) || t < 0 || t > 2147483647) return "invalid";
            if (t && t <= last) return "order";
            if (t) last = t;
        }
        return request(["set"].concat(times.map(String)));
    }

    Component.onCompleted: refresh()

    Process {
        id: helper
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.error) idle.error = result.error;
                    else idle.state = result.times;
                } catch (_) {
                    idle.error = "helper";
                }
            }
        }
        onExited: code => { if (code !== 0) idle.error = "helper"; }
    }
}
