pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.common.options
import "displayGeometry.js" as Geometry

// The screens and how they are arranged. A change is tried first, and goes back unless it is kept.
Singleton {
    id: root

    readonly property var outputs: state.outputs
    readonly property bool ready: state.ready
    readonly property bool busy: state.active || state.pending
    readonly property string error: state.error
    readonly property var focusedOutput: outputs.find(output => output.enabled
        && output.connector === (Hyprland.focusedMonitor?.name ?? state.snapshotFocus)) ?? null

    function screenFor(connector: string): var {
        return Quickshell.screens.find(screen => screen.name === connector) ?? null;
    }

    function logicalSize(id, width, height, rate, scale, transform): var {
        if (!ready || busy || error)
            return null;
        return Geometry.logicalSize(outputs.find(output => output.id === id),
                                    width, height, rate, scale, transform);
    }

    function arrangement(id, x, y, tolerance = 0, mode = null): var {
        if (!ready || busy || error)
            return null;
        return Geometry.arrangement(outputs, id, x, y, tolerance, mode);
    }

    // A proposal covers the entire connected set. Never retain references to
    // caller-owned rows while waiting for the compositor.
    readonly property int revision: state.revision
    readonly property bool layoutBusy: state.job !== null || store.saving
    readonly property string layoutError: state.failure || store.error
    readonly property string layoutScript: state.script
    readonly property bool canRestore: !busy && !layoutBusy && !error
        && !store.loadError && validLayout(store.document.previous)

    ChoicesFile {
        id: store
        path: Quickshell.env("HOME") + "/.config/sula/displays.json"
        onReadyChanged: Qt.callLater(root.reconcile)
    }

    function snapshot() {
        return outputs.map(o => {
            if (!o.enabled) return { id: o.id, enabled: false };
            const g = o.geometry;
            return { id: o.id, enabled: true, x: g.x, y: g.y, width: g.width,
                height: g.height, rate: o.currentRate, scale: g.scale, transform: g.transform,
                mirror: outputs.find(s => s.connector === o.mirrorOf)?.id ?? (o.mirrorOf ? "missing" : "") };
        });
    }

    function validLayout(rows, original = false) {
        if (!Array.isArray(rows) || rows.length !== outputs.length) return false;
        const rects = [];
        for (const o of outputs) {
            const r = rows.find(item => item?.id === o.id);
            if (!r || typeof r.enabled !== "boolean" || !/^[A-Za-z0-9_.-]+$/.test(o.connector))
                return false;
            if (!r.enabled) continue;
            const size = Geometry.logicalSize(o, r.width, r.height, r.rate, r.scale, r.transform);
            if (!size || !Number.isInteger(r.x) || !Number.isInteger(r.y)
                    || Math.abs(r.x) > 2147483647 || Math.abs(r.y) > 2147483647) return false;
            if (r.mirror) {
                const source = rows.find(s => s?.id === r.mirror);
                if (!source?.enabled || source.mirror || (!original &&
                        !outputs.some(s => s.id === source.id && s.internal))) return false;
                continue;
            }
            const rect = { x: r.x, y: r.y, width: size.width, height: size.height };
            if (!original && rects.some(b => rect.x < b.x + b.width && b.x < rect.x + rect.width
                    && rect.y < b.y + b.height && b.y < rect.y + rect.height)) return false;
            rects.push(rect);
        }
        return rects.length > 0 && (original || Geometry.components(rects).length === 1);
    }

    function sameOutput(now, r) {
        return r && r.enabled === now.enabled && (!now.enabled ||
            (r.width === now.width && r.height === now.height && r.rate === now.rate
            && r.transform === now.transform && Math.abs(r.scale - now.scale) < 0.00001
            && (r.mirror || "") === now.mirror && (now.mirror || (r.x === now.x && r.y === now.y))));
    }

    function matches(rows) {
        return snapshot().every(now => sameOutput(now, rows.find(item => item.id === now.id)));
    }

    function applyLayout(rows, expectedRevision) {
        if (busy || layoutBusy || !ready || error || !store.ready || store.loadError
                || revision !== expectedRevision || !validLayout(rows)) return false;
        return begin(JSON.parse(JSON.stringify(rows)), true);
    }

    function restoreLayout() {
        return canRestore && begin(store.document.previous, true);
    }

    function topology() {
        return JSON.stringify(outputs.map(o => [o.id, o.connector]).sort());
    }

    function begin(rows, save) {
        const before = snapshot();
        if (!validLayout(before, true)) {
            state.failure = "baseline";
            return false;
        }
        state.failure = "";
        state.attempted = topology();
        state.job = { rows, before, save, topology: state.attempted, rollback: false };
        if (matches(rows)) state.job = null;
        else submit(rows);
        return true;
    }

    function submit(rows) {
        // Check the whole set inside the same eval, before the first change.
        // Use byte escapes for arbitrary serials. Only validated connector
        // names and numeric fields enter the monitor specs.
        const lines = ["local monitors = hl.get_monitors({all=true})",
            "assert(#monitors == " + outputs.length + ")",
            "local ports = {} for _,m in ipairs(monitors) do ports[m.name] = m end"];
        const current = snapshot();
        const specs = [[], [], []];
        for (const o of outputs) {
            const r = rows.find(item => item.id === o.id);
            const serial = encodeURIComponent(o.serial).replace(/%([0-9A-F]{2})/g, "\\x$1")
                .replace(/'/g, "\\'");
            const port = "'" + o.connector + "'";
            lines.push("assert(ports[" + port + "] and (ports[" + port + "].serial or '') == '" + serial + "')");
            if (sameOutput(current.find(item => item.id === o.id), r)) continue;
            let spec = "hl.monitor({output=" + port + ",disabled=" + !r.enabled;
            if (r.enabled) {
                const mirror = outputs.find(s => s.id === r.mirror)?.connector ?? "";
                spec += ",mode='" + r.width + "x" + r.height + "@" + r.rate
                    + "',position='" + r.x + "x" + r.y + "',scale=" + r.scale
                    + ",transform=" + r.transform + ",mirror='" + mirror + "'";
            }
            specs[!r.enabled ? 2 : r.mirror ? 1 : 0].push(spec + "})");
        }
        state.script = lines.concat(...specs).join("\n");
    }

    function completed(script, failure) {
        if (!state.job || script !== state.script) return;
        state.script = "";
        state.job.failure = failure;
        // Monitor rules can take effect after eval returns.
        settle.restart();
    }

    Timer {
        id: settle
        interval: 300
        onTriggered: {
            state.job.verify = true;
            root.refresh();
        }
    }

    // Keep an unconfirmed layout out of displays.json. This timer lives in the
    // shell, even if the change disconnects the screen holding Settings.
    readonly property bool confirming: state.trial !== null
    readonly property int secondsLeft: state.remaining

    function keep() {
        const job = state.trial;
        if (!job || busy || error || topology() !== job.topology || !matches(job.rows)) return;
        state.trial = null;
        finish();
    }

    function revert() {
        const job = state.trial;
        if (!job) return;
        state.trial = null;
        if (job.topology !== topology() || error) {
            state.failure = "stale";
            state.job = null;
            return;
        }
        job.rollback = true;
        job.verify = false;
        submit(job.before);
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.confirming
        onTriggered: if (--state.remaining <= 0) root.revert()
    }

    function finish() {
        const job = state.job;
        if (job.save && !job.rollback)
            store.save({ layout: job.rows, previous: job.before });
        state.job = null;
    }

    function reconcile() {
        if (busy || !ready || !store.ready) return;
        const job = state.job;
        if (!job) {
            if (error || store.loadError || state.attempted === topology()) return;
            state.attempted = topology();
            const rows = store.document.layout;
            if (validLayout(rows) && !matches(rows)) begin(rows, false);
            return;
        }
        if (confirming) {
            if (error || job.topology !== topology() || !matches(job.rows)) {
                state.trial = null;
                state.failure = "stale";
                state.job = null;
            }
            return;
        }
        if (!job.verify) return;
        if (error || job.topology !== topology()) {
            state.failure = error || "stale";
            state.job = null;
            return;
        }
        if (job.rollback) {
            if (!matches(job.before)) state.failure = "restore";
            finish();
        } else if (!job.failure && matches(job.rows)) {
            if (job.save) {
                state.remaining = 15;
                state.trial = job;
            } else finish();
        } else {
            state.failure = job.failure || "verify";
            if (matches(job.before)) state.job = null;
            else {
                job.rollback = true;
                job.verify = false;
                submit(job.before);
            }
        }
    }

    function refresh(): void {
        state.pending = true;
        Qt.callLater(start);
    }

    function start(): void {
        if (state.active || !state.pending)
            return;
        state.active = true;
        state.pending = false;
        query.running = true;
    }

    Component.onCompleted: refresh()

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            switch (event.name) {
            case "monitoradded":
            case "monitoraddedv2":
            case "monitorremoved":
            case "monitorremovedv2":
                root.refresh();
                break;
            case "configreloaded":
                settle.stop();
                state.trial = null;
                state.job = null;
                state.script = "";
                state.attempted = "";
                root.refresh();
                break;
            }
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() { root.refresh(); }
    }

    QtObject {
        id: state
        property int revision: 0
        property var job: null
        property var trial: null
        property int remaining: 0
        property string script: ""
        property string failure: ""
        property string attempted: ""
        property var outputs: []
        property bool ready: false
        property bool pending: false
        property bool active: false
        property string error: ""
        property string snapshotFocus: ""
        property var ambiguous: new Set()
    }

    Process {
        id: query
        command: ["timeout", "--kill-after=1s", "3s", "hyprctl", "-j", "monitors", "all"]
        stdout: StdioCollector { id: reply }
        stderr: StdioCollector {}

        onExited: (code, status) => {
            if (!state.pending) {
                if (code !== 0 || status !== 0) {
                    state.error = "query";
                } else {
                    try {
                        root.accept(JSON.parse(reply.text));
                        state.error = "";
                        state.ready = true;
                    } catch (_) {
                        state.error = "invalid";
                    }
                }
            }
            state.active = false;
            root.start();
            root.reconcile();
        }
    }

    function accept(monitors): void {
        if (!Array.isArray(monitors))
            throw new Error("Expected a monitor list");

        const connectors = new Set();
        const seen = new Set();
        const ambiguous = new Set(state.ambiguous);
        const next = [];
        let focus = "";
        for (const monitor of monitors) {
            const connector = monitor?.name;
            if (typeof connector !== "string" || !connector || connectors.has(connector))
                throw new Error("Invalid monitor connector");
            connectors.add(connector);

            const make = String(monitor.make ?? "").trim();
            const model = String(monitor.model ?? "").trim();
            const serial = String(monitor.serial ?? "").trim();
            const hardwareKey = JSON.stringify([make, model, serial]);
            const identified = serial && !/^(?:0+|unknown|none|n\/a)$/i.test(serial);
            if (identified && seen.has(hardwareKey))
                ambiguous.add(hardwareKey);
            if (identified)
                seen.add(hardwareKey);

            const enabled = monitor.disabled !== true;
            if (enabled && monitor.focused === true)
                focus = connector;
            next.push({
                id: "",
                serial: String(monitor.serial ?? ""),
                hardwareKey,
                identified,
                connector,
                name: [make, model].filter(Boolean).join(" ") || connector,
                internal: /^(?:eDP|LVDS|DSI)(?:-|$)/i.test(connector),
                enabled,
                modes: Array.isArray(monitor.availableModes)
                    ? monitor.availableModes.filter(mode => typeof mode === "string")
                    : [],
                geometry: enabled ? {
                    x: monitor.x, y: monitor.y,
                    width: monitor.width, height: monitor.height,
                    refreshRate: monitor.refreshRate, scale: Geometry.exactScale(monitor.scale),
                    transform: monitor.transform
                } : null,
                mirrorOf: monitor.mirrorOf && monitor.mirrorOf !== "none" ? monitor.mirrorOf : ""
            });
        }

        for (const output of next) {
            output.resolutions = Geometry.resolutions(output.modes);
            output.currentRate = Geometry.currentRate(output.resolutions, output.geometry);
            for (const group of output.resolutions)
                group.scales = Geometry.scales(group.width, group.height, output.geometry?.scale);

            // Remember collisions after unplug so the remaining twin keeps its ID.
            output.id = output.identified && !ambiguous.has(output.hardwareKey)
                ? "hardware:" + output.hardwareKey
                : "connector:" + JSON.stringify([output.connector, output.hardwareKey]);
            delete output.hardwareKey;
            delete output.identified;
        }
        state.ambiguous = ambiguous;
        state.snapshotFocus = focus;
        state.outputs = next;
        state.revision++;
    }
}
