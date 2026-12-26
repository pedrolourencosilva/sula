pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// When the screen locks, turns off and the computer sleeps. hypridle does it, also without sula: scripts/idle-config reads the
// times it has and gives it the chosen ones, leaving the person's own file as it is.
Singleton {
    id: idle

    // Seconds, 0 for never
    property var times: null
    readonly property bool ready: times !== null || error !== ""
    readonly property bool available: times !== null
    readonly property int lock: times?.[0] ?? 0
    readonly property int screenOff: times?.[1] ?? 0
    readonly property int sleep: times?.[2] ?? 0
    readonly property bool busy: helper.running
    property string error: ""         // why the times cannot be told: "missing", "stopped", "custom", "conflict"…
    property bool refused: false      // the last choice was not taken
    property bool waiting: false      // an app keeps the screen awake: the new times wait for it

    readonly property var choices: ({ lock: [60, 120, 180, 300, 600, 900, 1800, 3600, 0], screenOff: [120, 180, 300, 600, 900, 1800, 3600, 7200, 0],
        sleep: [300, 600, 900, 1800, 3600, 7200, 10800, 0] })
    readonly property var fields: ["lock", "screenOff", "sleep"]

    // Each comes after the one before. The one chosen stays as chosen, and the others make room for it.
    function fitted(field, seconds) {
        const at = fields.indexOf(field), next = [lock, screenOff, sleep];
        next[at] = seconds;
        if (seconds === 0) return next;
        let edge = seconds;
        for (let i = at + 1; i < 3; i++) {
            if (next[i] && next[i] <= edge) next[i] = choices[fields[i]].find(t => t > edge) ?? 0;
            if (next[i]) edge = next[i];
        }
        edge = seconds;
        for (let i = at - 1; i >= 0; i--) {
            if (next[i] >= edge) next[i] = choices[fields[i]].filter(t => t && t < edge).pop() ?? 0;
            if (next[i]) edge = next[i];
        }
        return next;
    }
    property var wanted: null   // chosen while the one before was being saved
    property var before: null
    function set(field, seconds) {
        if (!available) return;
        const next = fitted(field, seconds);
        if (!busy) before = times;
        times = next;   // shown at once
        refused = false;
        if (busy) { wanted = next; return; }
        run(["set"].concat(next.map(String)));
    }
    function refresh() { if (!busy) run(["get"]); }
    function run(args) {
        later.running = false;   // it is asked again after this one
        helper.command = [Quickshell.shellPath("scripts/idle-config")].concat(args);
        helper.running = true;
    }

    Process {
        id: helper
        stdout: StdioCollector { id: reply }
        onExited: {
            let result = { error: "helper" };
            try { result = JSON.parse(reply.text); } catch (_) {}
            const setting = command[1] === "set";
            if (idle.wanted) {
                const next = idle.wanted;
                idle.wanted = null;
                if (!result.error) idle.before = result.times;
                Qt.callLater(() => idle.run(["set"].concat(next.map(String))));
                return;
            }
            if (setting && result.error) {
                idle.times = idle.before;
                idle.refused = true;
                return;
            }
            idle.error = result.error ?? "";
            idle.times = result.times ?? null;
            if (setting) idle.waiting = result.waiting === true;
            if (idle.waiting) later.running = true;
        }
    }
    // Only while there is something to wait for. Without sula, the times are there from the next login.
    Process {
        id: later
        command: [Quickshell.shellPath("scripts/idle-config"), "wait"]
        onExited: code => { if (code === 0) idle.waiting = false; }
    }
}
