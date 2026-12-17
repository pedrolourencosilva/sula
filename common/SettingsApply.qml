pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    // One entry per owner. Only validated, committed values belong in new scripts.
    readonly property var overrides: ({
        blur: Blur.script
    })
    readonly property bool ready: Options.ready && !Options.saving
    readonly property bool busy: active !== null
    property int generation: 0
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
            kyma_originals = kyma_originals or {}
            local saved = kyma_originals["${name}"] or {}
            kyma_originals["${name}"] = saved
            local function baseline(key)
                if saved[key] == nil then
                    local value, err = hl.get_config(key)
                    assert(value ~= nil, err)
                    saved[key] = value
                end
                return saved[key]
            end
            ${script}
            return "kyma-applied"
        `;
    }

    // Recompute pending work from the latest snapshot after each exit. Never
    // start a second writer, even if a reload made the first result obsolete.
    function dispatch() {
        if (!ready || busy) return;
        for (const name of Object.keys(overrides)) {
            const script = overrides[name];
            if (script === attempted[name]) continue;
            attempted[name] = script;
            active = { name, script, generation };
            worker.command = ["hyprctl", "eval", command(name, script)];
            worker.running = true;
            return;
        }
    }

    Process {
        id: worker
        stdout: StdioCollector { id: output }
        onExited: (code, status) => {
            const job = root.active;
            if (job.generation === root.generation && job.script !== root.overrides[job.name]) {
                delete root.attempted[job.name];
            } else if (job.generation === root.generation) {
                const next = Object.assign({}, root.errors);
                if (code !== 0 || status !== 0) next[job.name] = "command";
                else if (!['kyma-applied', '"kyma-applied"'].includes(output.text.trim())) next[job.name] = "eval";
                else delete next[job.name];
                root.errors = next;
            }
            root.active = null;
            root.schedule();
        }
    }
}
