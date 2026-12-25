pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The keyboards, mice and touchpads, and what Hyprland has set for them.
Scope {
    id: root

    readonly property bool ready: state.snapshot !== null
    readonly property bool hardwareReady: state.hardware !== null
    readonly property bool busy: state.busy
    readonly property string error: state.error
    readonly property var hardware: state.hardware ?? []
    readonly property var devices: state.snapshot?.devices ?? []
    readonly property var globals: state.snapshot?.globals ?? ({})
    readonly property bool hasMouse: hardware.some(device => device.kinds.includes("mouse"))
    readonly property bool hasTouchpad: hardware.some(device => device.kinds.includes("touchpad"))
    readonly property bool hasKeyboard: hardware.some(device => device.kinds.includes("keyboard"))

    function acquire() {
        if (++state.users === 1) refresh();
        let held = true;
        return function() {
            if (!held) return;
            held = false;
            if (--state.users === 0) Qt.callLater(state.stopIfUnused);
        };
    }

    function refresh() {
        if (state.users === 0 || state.stopping) return;
        state.busy = true;
        if (worker.running) {
            worker.write("refresh\n");
        } else {
            state.error = "";
            worker.running = true;
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout" || event.name === "configreloaded")
                root.refresh();
        }
    }

    QtObject {
        id: state
        property int users: 0
        property bool stopping: false
        property bool busy: false
        property var hardware: null
        property var snapshot: null
        property string error: ""

        function stopIfUnused() {
            if (users !== 0) return;   // what was last read stays, so that it is there at once the next time
            busy = false;
            error = "";
            if (worker.running) {
                stopping = true;
                worker.running = false;
            }
        }
    }

    Process {
        id: worker
        command: ["/usr/bin/python3", Quickshell.shellDir + "/scripts/input-devices"]
        stdinEnabled: true

        stdout: SplitParser {
            onRead: line => {
                if (state.stopping || state.users === 0) return;
                const message = JSON.parse(line);
                if (message.invalidate) {   // a device came or went: what is known stays until the answer
                    state.busy = true;
                } else if (message.hardware !== undefined) {
                    state.hardware = message.hardware;
                } else {
                    state.snapshot = message;
                    state.error = message.devices === null ? "devices"
                        : message.globals === null || Object.keys(message.globals).length === 0
                            ? "globals" : "";
                    state.busy = false;
                }
            }
        }

        onExited: {
            const stopped = state.stopping;
            state.stopping = false;
            state.busy = false;
            if (state.users === 0) return;
            if (stopped) { root.refresh(); return; }
            state.hardware = null;
            state.snapshot = null;
            state.error = "helper";
        }
    }
}
