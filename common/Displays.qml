pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "displayGeometry.js" as Geometry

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
            case "configreloaded":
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
                    refreshRate: monitor.refreshRate, scale: monitor.scale,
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
    }
}
