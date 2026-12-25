pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The brightness of a screen: its own backlight, or an external one over the video cable.
Singleton {
    id: root

    readonly property real maximum: state.maximum
    readonly property real level: state.wanted?.level ?? state.writing?.level ?? state.level
    readonly property string error: state.error
    readonly property bool busy: reader.running || writer.running || state.refreshPending
    readonly property bool watching: events.running

    // An external screen is asked for its brightness only while something shows it, and once per
    // connection: asking wakes a slow DDC exchange over the video cable, which some monitors answer
    // badly when they are waking up.
    function acquire() {
        ddc.users++;
        wakeRows();
        let held = true;
        return function() {
            if (!held) return;
            held = false;
            ddc.users--;
        };
    }

    // Keep the panel's scalar API independent of the much slower DDC queue.
    function external(id: string): var {
        const row = ddc.rows.find(r => r.id === id);
        if (!row) return null;
        return {
            available: !!row.maximum && ddc.ready,
            busy: row.probe || row.wanted !== undefined || ddc.active === row.token,
            level: (row.wanted ?? row.writing ?? row.raw) / (row.maximum || 1),
            maximum: row.maximum,
            error: row.error
        };
    }

    QtObject {
        id: ddc
        readonly property bool ready: Displays.ready && !Displays.busy && !Displays.error
        property var rows: []
        property int serial: 0
        property int active: 0
        property int users: 0
        onReadyChanged: root.syncDisplays()
    }

    Connections {
        target: Displays
        function onOutputsChanged() { root.syncDisplays(); }
    }

    // A screen that was asleep is asked again when the page opens or the screens change, never on a timer.
    function wakeRows(): void {
        for (const row of ddc.rows) row.asleep = false;
        Qt.callLater(runDdc);
    }

    function syncDisplays(): void {
        if (!ddc.ready) return;
        ddc.rows = Displays.outputs.filter(o => !o.internal && o.enabled && o.connector).map(o => {
            const previous = ddc.rows.find(r => r.id === o.id && r.connector === o.connector);
            return previous ?? { id: o.id, connector: o.connector, serial: o.serial ?? "",
                token: ++ddc.serial, probe: true, maximum: 0, raw: 0, error: "" };
        });
        wakeRows();
    }

    function runDdc(): void {
        if (!ddc.ready || ddc.active || helper.running) return;
        const row = ddc.rows.find(r => r.wanted !== undefined) ?? (ddc.users ? ddc.rows.find(r => r.probe && !r.asleep) : undefined);
        if (!row) return;
        row.writing = row.wanted;
        delete row.wanted;
        ddc.active = row.token;
        helper.command = ["timeout", "-k", "1s", "10s", Quickshell.shellDir + "/scripts/display-brightness",
            row.connector, row.serial, row.edid ?? "", row.probe ? "" : String(row.writing)];
        helper.running = true;
    }

    Process {
        id: helper
        stdout: StdioCollector { id: result }
        stderr: StdioCollector {}
        onExited: (code, status) => {
            const row = ddc.rows.find(r => r.token === ddc.active);
            if (row) {
                let reply = null;
                if (!code && !status) {
                    try { reply = JSON.parse(result.text); } catch (_) {}
                }
                const asleep = reply?.error === "asleep";
                row.asleep = asleep;
                row.error = asleep ? "" : code === 124 ? "timeout" : (reply?.error ?? (reply?.raw === undefined ? "unavailable" : ""));
                if (asleep) {
                    // Nothing was said to it: what is known stays, and a first question waits.
                } else if (!row.error) {
                    row.raw = reply.raw;
                    if (row.probe) {
                        row.edid = reply.edid;
                        row.maximum = reply.maximum;
                    }
                } else if (row.error !== "write") {
                    row.maximum = 0;
                    delete row.wanted;
                }
                row.probe = asleep && row.probe;
                delete row.writing;
                ddc.rows = ddc.rows.slice();
            }
            ddc.active = 0;
            Qt.callLater(root.runDdc);
        }
    }

    function available(id: string): bool {
        if (!maximum || !Displays.ready || Displays.busy || Displays.error)
            return false;
        const panels = Displays.outputs.filter(output => output.internal);
        return panels.length === 1 && panels[0].enabled && panels[0].id === id;
    }

    function set(id: string, level: real): bool {
        const row = ddc.rows.find(r => r.id === id);
        if (!row) return available(id) && request(level, id);
        if (!ddc.ready || !row.maximum || !Number.isFinite(level)) return false;
        row.wanted = Math.round(Math.max(0, Math.min(1, level)) * row.maximum);
        ddc.rows = ddc.rows.slice();
        Qt.callLater(runDdc);
        return true;
    }

    // Existing bar instances use only the panel writer.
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

    Component.onCompleted: {
        refresh();
        syncDisplays();
    }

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
        command: ["sh", "-c", "w=; command -v setpriv >/dev/null && w='setpriv --pdeathsig TERM'; "   // ends with a killed shell
            + "exec $w udevadm monitor --kernel --subsystem-match=backlight"]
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
