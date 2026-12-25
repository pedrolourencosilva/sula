pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The programs that start with the session: listed, added, turned off.
Scope {
    id: root

    readonly property bool ready: snapshot !== null
    property bool busy: false   // not `worker.running`, which is true only once it has started
    readonly property string error: resultError
    readonly property var entries: (snapshot?.entries ?? []).map(row => {
        const app = DesktopEntries.byId(row.id.slice(0, -8));
        return Object.assign({}, row, { name: app?.name || row.name || row.id, icon: app?.icon ?? "" });
    }).sort((a, b) => a.name.localeCompare(b.name) || a.id.localeCompare(b.id))

    readonly property var candidates: {
        const occupied = new Set(entries.map(row => row.id));
        return ready ? DefaultApps.applications.filter(app => !occupied.has(app.id)) : [];
    }

    property var snapshot: null
    property string resultError: ""

    function refresh(): bool { return run("list"); }
    function sync(): bool { return run("sync"); }
    function add(id: string): bool { return change("add", id); }
    function remove(id: string): bool { return change("remove", id); }

    // Shown at once; the answer says what is true. A few in a row wait their turn.
    function setOn(id: string, on: bool): void {
        snapshot = Object.assign({}, snapshot, { entries: snapshot.entries.map(row => row.id === id ? Object.assign({}, row, { enabled: on }) : row) });
        queue = [...queue.filter(job => job.id !== id), { id, on }];
        next();
    }
    property var queue: []
    function next() {
        if (busy || queue.length === 0) return;
        const job = queue[0];
        queue = queue.slice(1);
        change(job.on ? "on" : "off", job.id);
    }

    function change(action, id) {
        if (!/^[^/\u0000-\u001f\u007f]+\.desktop$/.test(id) || id.startsWith("."))
            return false;
        return run(action, id);
    }

    function run(action, id) {
        if (busy)
            return false;

        resultError = "";
        worker.command = ["timeout", "--kill-after=1s", "10s",
                          Quickshell.shellPath("scripts/startup-apps"), action];
        if (id !== undefined)
            worker.command = [...worker.command, id];
        busy = true;
        worker.running = true;
        return true;
    }

    Component.onCompleted: refresh()

    Process {
        id: worker

        stdout: StdioCollector { id: output }
        onExited: code => {
            try {
                if (code !== 0) throw new Error("The helper failed");
                const result = JSON.parse(output.text);
                if (Array.isArray(result.entries) && root.queue.length === 0)   // else a later choice would jump back
                    root.snapshot = result;
                root.resultError = result.error;
            } catch (_) {
                root.resultError = "command";
            }
            root.busy = false;
            Qt.callLater(root.next);
        }
    }
}
