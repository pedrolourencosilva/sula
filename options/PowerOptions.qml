pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The power profile of the system (saver, balanced, performance), read and set only while something holds it.
Scope {
    id: root

    readonly property bool ready: state.snapshot !== null
    readonly property bool available: ready && state.snapshot.profiles.length > 0
    readonly property var profiles: available ? state.snapshot.profiles : []
    readonly property string profile: available ? state.snapshot.profile : ""
    readonly property bool setting: state.setting
    readonly property string error: state.error || state.snapshot?.error || ""

    function acquire() {
        if (++state.users === 1 && !backend.running)
            backend.running = true;
        let held = true;
        return function() {
            if (!held) return;
            held = false;
            if (--state.users !== 0) return;
            Qt.callLater(state.stopIfUnused);
        };
    }

    function set(id: string): string {
        if (state.users === 0 || !available) return "unavailable";
        if (!profiles.includes(id)) return "unsupported";
        if (setting || !backend.running) return "busy";   // what is shown may be from the last time
        state.error = "";
        if (id === profile) return "";
        state.setting = true;
        backend.write(id + "\n");
        return "";
    }

    QtObject {
        id: state
        property int users: 0
        property bool stopping: false
        property var snapshot: null
        property bool setting: false
        property string error: ""

        function stopIfUnused() {
            if (users !== 0) return;   // what was last read stays, so that it is there at once the next time
            setting = false;
            error = "";
            if (backend.running) {
                stopping = true;
                backend.running = false;
            }
        }
    }

    Process {
        id: backend
        command: ["/usr/bin/python3", Quickshell.shellDir + "/scripts/power-profiles"]
        stdinEnabled: true

        stdout: SplitParser {
            onRead: line => {
                if (state.stopping) return;
                const message = JSON.parse(line);
                if (message.type === "state") {
                    state.snapshot = message;
                } else if (message.type === "result") {
                    state.error = message.error;
                    state.setting = false;
                }
            }
        }

        onExited: {
            const stopped = state.stopping;
            state.stopping = false;
            state.setting = false;
            if (state.users === 0) return;
            if (stopped) {
                backend.running = true;
            } else {
                state.error = "backend";
                state.snapshot = { profiles: [], profile: "" };
            }
        }
    }
}
