pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property real maximum: state.maximum
    readonly property real level: state.wanted?.level ?? state.writing?.level ?? state.level
    readonly property string error: state.error
    readonly property bool busy: reader.running || writer.running || state.refreshPending
    readonly property bool watching: events.running

    function available(id: string): bool {
        if (!maximum || !Displays.ready || Displays.busy || Displays.error)
            return false;
        const panels = Displays.outputs.filter(output => output.internal);
        return panels.length === 1 && panels[0].enabled && panels[0].id === id;
    }

    function set(id: string, level: real): bool {
        return available(id) && request(level, id);
    }

    // Existing bar instances share the writer without loading display discovery.
    function request(level, id = null): bool {
        if (!maximum || !Number.isFinite(level))
            return false;
        state.wanted = { level: Math.min(1, Math.max(0.01, level)), id };
        dispatch();
        return true;
    }

    function refresh(): void {
        state.refreshPending = true;
        Qt.callLater(dispatch);
    }

    function dispatch(): void {
        if (reader.running || writer.running)
            return;
        if (state.refreshPending) {
            state.refreshPending = false;
            reader.running = true;
            return;
        }

        const wanted = state.wanted;
        state.wanted = null;
        if (!wanted || !maximum || (wanted.id !== null && !available(wanted.id)))
            return;

        state.writing = wanted;
        const raw = Math.max(1, Math.round(wanted.level * maximum));
        writer.command = ["timeout", "3s", "brightnessctl", "-q", "-c", "backlight",
            "-d", state.device, "set", String(raw)];
        writer.running = true;
    }

    QtObject {
        id: state
        property string device: ""
        property real maximum: 0
        property real level: 0
        property string error: ""
        property bool refreshPending: false
        property var wanted: null
        property var writing: null
    }

    Component.onCompleted: refresh()

    Process {
        id: reader
        command: ["timeout", "3s", "brightnessctl", "-l", "-m", "-c", "backlight"]
        stdout: StdioCollector { id: reply }
        stderr: StdioCollector {}
        onExited: (code, status) => {
            if (!state.refreshPending) {
                const rows = reply.text.trim().split("\n").filter(line => line.trim());
                const [name, type, raw, , max] = (rows[0] ?? "").split(",");
                const now = Number(raw);
                const limit = Number(max);
                const valid = code === 0 && status === 0 && rows.length === 1
                    && /^[A-Za-z0-9_.-]+$/.test(name ?? "") && name !== "." && name !== ".."
                    && type === "backlight" && /^\d+$/.test(raw ?? "") && /^\d+$/.test(max ?? "")
                    && Number.isSafeInteger(limit) && limit > 0 && now <= limit;

                if (!valid || (state.device && name !== state.device))
                    state.wanted = null;
                state.device = valid ? name : "";
                state.maximum = valid ? limit : 0;
                state.level = valid ? now / limit : 0;
                state.writing = null;
                if (code !== 0 || status !== 0)
                    state.error = "read";
                else if (rows.length > 1)
                    state.error = "ambiguous";
                else if (rows.length === 1 && !valid)
                    state.error = "invalid";
                else if (state.error !== "write")
                    state.error = "";
            }
            Qt.callLater(root.dispatch);
        }
    }

    Process {
        id: writer
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: (code, status) => {
            state.error = code === 0 && status === 0 ? "" : "write";
            root.refresh();
        }
    }

    // Kernel hotkeys and backlight device changes emit uevents.
    Process {
        id: events
        running: true
        command: ["udevadm", "monitor", "--kernel", "--subsystem-match=backlight"]
        stderr: StdioCollector {}
        stdout: SplitParser {
            onRead: line => {
                const action = /^KERNEL\s*\[[^\]]+\]\s+(add|remove|change)\s/.exec(line)?.[1];
                if (!action)
                    return;
                if (action !== "change") {
                    state.device = "";
                    state.maximum = 0;
                    state.wanted = null;
                }
                root.refresh();
            }
        }
    }

    FileView {
        path: state.device ? "/sys/class/backlight/" + state.device + "/brightness" : ""
        watchChanges: true
        onFileChanged: { reload(); root.refresh(); }
    }

    FileView {
        path: state.device ? "/sys/class/backlight/" + state.device + "/max_brightness" : ""
        watchChanges: true
        onFileChanged: { reload(); root.refresh(); }
    }
}
