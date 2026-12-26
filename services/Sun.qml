pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common.options

// Whether the sun is down, and when that changes next. One helper sleeps until then, only while something follows it.
Singleton {
    id: root

    readonly property bool wanted: Options.stored("nightLightMode") === "night"
    readonly property bool night: state.night
    readonly property var boundary: state.boundary   // the next sunset or sunrise, in ms; null when there is none
    readonly property bool known: state.known
    readonly property string error: state.error

    QtObject {
        id: state
        readonly property string key: root.wanted ? JSON.stringify(Options.stored("nightLightLocation") ?? null) : ""
        property string workerKey: ""
        property bool stopping: false
        property bool known: false
        property bool night: false
        property var boundary: null
        property string error: ""
        onKeyChanged: Qt.callLater(root.restart)
    }
    Component.onCompleted: restart()

    function restart() {
        if (state.workerKey === state.key) return;
        state.error = "";
        state.known = false;
        state.boundary = null;
        if (state.key === "") state.night = false;
        if (state.workerKey !== "") {
            state.stopping = true;
            helper.running = false;
        } else if (state.key !== "") {
            state.workerKey = state.key;
            helper.command = ["bash", "-c", 'exec python3 "$@"', "night-light-solar",
                Quickshell.shellPath("scripts/night-light-solar"), state.key];
            helper.running = true;
        }
    }

    Process {
        id: helper
        stdout: SplitParser {
            onRead: line => {
                if (state.stopping || state.workerKey !== state.key) return;
                const result = JSON.parse(line);
                state.known = false;   // night and boundary change together for who follows them
                state.night = result.night;
                state.boundary = result.next === null ? null : result.next * 1000;
                state.error = result.error;
                state.known = !result.error;
            }
        }
        onExited: {
            const replaced = state.stopping || state.workerKey !== state.key;
            state.stopping = false;
            state.workerKey = "";
            if (!replaced || state.key === "") state.night = false;
            state.known = false;
            state.boundary = null;
            state.error = replaced ? "" : "schedule";
            if (replaced) Qt.callLater(root.restart);
        }
    }
}
