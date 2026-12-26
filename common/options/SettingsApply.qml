pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.common
import qs.services

// Gives Hyprland what sula sets of it, all through one place, and again after it reads its own config.
Singleton {
    id: root

    // One entry per owner. Only validated, committed values belong in new scripts.
    readonly property var overrides: ({
        shortcuts: Shortcuts.overrideScript,
        blur: Blur.script,
        displays: Displays.layoutScript || undefined,
        pointerSize: Accessibility.pointerOverride,
        keyboardLayouts: KeyboardOptions.layoutOverride,
        mouseScroll: MouseOptions.scrollOverride,
        touchpadNaturalScroll: TouchpadOptions.overrideScript("naturalScroll"),
        touchpadTapToClick: TouchpadOptions.overrideScript("tapToClick"),
        touchpadDisableWhileTyping: TouchpadOptions.overrideScript("disableWhileTyping")
    })
    readonly property bool ready: Options.ready && !Options.saving
    readonly property bool busy: active !== null
    property int generation: 0
    property var results: ({})
    property var errors: ({})
    property var attempted: ({})
    property var active: null

    Component.onCompleted: schedule()
    onReadyChanged: schedule()
    onOverridesChanged: schedule()
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "configreloaded") return;
            root.generation++;
            root.attempted = {};
            root.errors = {};
            root.results = {};
            root.schedule();
        }
    }

    function schedule() {
        Qt.callLater(dispatch);
    }

    function retry(name) {
        if (!errors[name]) return;
        delete attempted[name];
        schedule();
    }

    // The Lua state outlives the shell but is replaced on config reload.
    // Keep originals there so even a restart with a removed choice can undo it.
    function command(name, script) {
        return `
            sula_originals = sula_originals or {}
            local saved = sula_originals["${name}"] or {}
            sula_originals["${name}"] = saved
            local function baseline(key)
                if saved[key] == nil then
                    local value, err = hl.get_config(key)
                    assert(value ~= nil, err)
                    saved[key] = value
                end
                return saved[key]
            end
            local result = "sula-applied"
            ${script}
            return result
        `;
    }

    // Recompute pending work from the latest snapshot after each exit. Never
    // start a second writer, even if a reload made the first result obsolete.
    function dispatch() {
        if (!ready || busy) return;
        for (const name of Object.keys(overrides)) {
            const override = overrides[name];
            if (override === undefined) {
                delete attempted[name];
                continue;
            }
            if (override === attempted[name]) continue;
            attempted[name] = override;
            const script = override.script ?? override;
            active = { name, override, script, generation, beforeEval: !!override.beforeEval };
            worker.command = override.beforeEval ?? ["hyprctl", "eval", command(name, script)];
            worker.running = true;
            return;
        }
    }

    Process {
        id: worker
        stdout: StdioCollector { id: output }
        onExited: (code, status) => {
            const job = root.active;
            const reply = output.text.trim().replace(/^"(.*)"$/, "$1");
            if (job.beforeEval && code === 0 && status === 0 && reply === "ok"
                && job.generation === root.generation && job.override === root.overrides[job.name]) {
                job.beforeEval = false;
                worker.command = ["hyprctl", "eval", root.command(job.name, job.script)];
                worker.running = true;
                return;
            }
            if (job.generation === root.generation && job.override !== root.overrides[job.name]) {
                delete root.attempted[job.name];
            } else if (job.generation === root.generation) {
                const next = Object.assign({}, root.errors);
                const results = Object.assign({}, root.results);
                delete results[job.name];
                if (code !== 0 || status !== 0) {
                    next[job.name] = "command";
                } else if (job.beforeEval) {
                    next[job.name] = "command";
                } else if (reply === "ok" || reply === "sula-applied") {   // Hyprland only says "ok"
                    delete next[job.name];
                } else if (reply.startsWith("sula-applied:")) {
                    try {
                        results[job.name] = JSON.parse(reply.slice("sula-applied:".length));
                        delete next[job.name];
                    } catch (_) {
                        next[job.name] = "eval";
                    }
                } else {
                    next[job.name] = "eval";
                }
                root.results = results;
                root.errors = next;
            }
            if (job.name === "displays") {
                delete root.attempted.displays;
                if (job.generation === root.generation)
                    Displays.completed(job.script, root.errors.displays || "");
            }
            if (job.name === "keyboardLayouts" && job.generation === root.generation)
                KeyboardOptions.refresh();
            if (job.name === "shortcuts" && job.generation === root.generation)
                Shortcuts.reread();
            if (job.name === "mouseScroll" && job.generation === root.generation)
                MouseOptions.refresh();
            if (job.name.startsWith("touchpad") && job.generation === root.generation)
                TouchpadOptions.refresh();
            root.active = null;
            root.schedule();
        }
    }
}
