pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: lid

    readonly property var actions: Options.stored("lidActions") ?? Options.defaults.lidActions
    readonly property string battery: actions[0]
    readonly property string ac: actions[1]
    readonly property bool configured: battery !== "sleep" || ac !== "sleep"
    readonly property string request: !Options.ready ? "" : configured ? battery + " " + ac : ""
    property bool ready: false
    property bool available: false
    property bool inhibited: false
    property string error: ""
    property string pending: ""

    function set(batteryAction, acAction) {
        return Options.set("lidActions", [batteryAction, acAction]);
    }
    function reset() { return Options.unset("lidActions"); }

    // The default needs only a one-shot hardware probe when the page opens.
    function refresh() {
        if (saving || (request && helper.running && !error)) return;
        start(request || "probe");
    }

    function start(args) {
        pending = args;
        inhibited = false;
        ready = false;
        error = "";
        if (helper.running) helper.running = false;
        else launch();
    }

    function launch() {
        if (!pending) return;
        helper.command = [Quickshell.shellDir + "/scripts/lid-policy"].concat(pending.split(" "));
        pending = "";
        helper.running = true;
    }

    onRequestChanged: Qt.callLater(sync)
    readonly property bool saving: Options.saving
    onSavingChanged: if (!saving) Qt.callLater(sync)
    Component.onCompleted: Qt.callLater(sync)
    function sync() {
        if (saving) return;
        if (pending) { pending = request || "probe"; return; }
        const target = request || "probe";
        if ((request || helper.running) && helper.command.slice(1).join(" ") !== target) start(target);
    }

    Process {
        id: helper
        stdinEnabled: true
        stdout: SplitParser {
            onRead: data => {
                if (lid.pending) return;
                const state = JSON.parse(data);
                lid.available = !!state.available;
                lid.inhibited = !!state.inhibited;
                lid.error = state.error || "";
                lid.ready = true;
            }
        }
        onExited: (code, status) => {
            lid.inhibited = false;
            if (lid.pending) lid.launch();
            else if (code || lid.request || !lid.ready) {
                lid.ready = true;
                lid.error = "helper";
            }
        }
    }
}
