pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    readonly property var availableLayouts: catalog
    readonly property var configuredLayouts: current.map(pair => {
        const id = layoutId(pair.layout, pair.variant);
        const entry = catalogById[id];
        return { id, layout: pair.layout, variant: pair.variant, name: entry?.name ?? id,
            known: entry !== undefined };
    })
    readonly property bool ready: readError === "" && current.length > 0
    readonly property bool catalogReady: catalog.length > 0
    readonly property bool available: ready && !customFile
    readonly property bool busy: readWorker.running || readPending || Options.saving
        || SettingsApply.busy
    readonly property string error: readError || (customFile ? "custom-keymap" : "")
        || applyError || catalogError || Options.error
    readonly property string repeatPreset: Options.stored("keyboardRepeat") ?? "default"
    readonly property bool repeatReady: Options.ready
    readonly property bool repeatBusy: Options.saving || SettingsApply.busy
    readonly property string repeatError: SettingsApply.errors.keyboardRepeat ?? ""

    readonly property string helper: Quickshell.shellDir + "/scripts/keyboard-options"
    readonly property string storedLayouts: JSON.stringify(Options.stored("keyboardLayouts") ?? null)
    readonly property string applyError: SettingsApply.errors.keyboardLayouts ?? ""
    // A removal can undo an override left in this compositor by an earlier shell.
    readonly property var layoutOverride: storedLayouts === "null"
        ? layoutScript(null)
        : makeOverride(JSON.parse(storedLayouts))
    readonly property string repeatOverride: repeatScript(repeatPreset)

    property var catalog: []
    property var catalogById: Object.create(null)
    property var current: []
    property bool customFile: false
    property string readError: ""
    property string catalogError: ""
    property bool readPending: false

    Component.onCompleted: {
        catalogWorker.running = true;
        refresh();
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" || event.name === "activelayout")
                root.refresh();
        }
    }

    function layoutId(layout, variant) {
        return variant ? layout + "(" + variant + ")" : layout;
    }

    function refresh() {
        readPending = true;
        Qt.callLater(read);
    }

    function read() {
        if (!readPending || readWorker.running) return;
        readPending = false;
        readWorker.running = true;
    }

    function parse(config) {
        const layouts = config.kb_layout.split(",").map(value => value.trim());
        const variants = config.kb_variant.split(",").map(value => value.trim());
        if (variants.slice(layouts.length).some(value => value !== ""))
            throw new Error("Unpaired XKB variant");
        const pairs = layouts.map((layout, index) => ({ layout, variant: variants[index] ?? "" }));
        if (!Options.valid("keyboardLayouts", pairs))
            throw new Error("Invalid XKB layout list");
        return pairs;
    }

    function editStatus() {
        if (busy) return "busy";
        if (!available || !Options.ready) return "unavailable";
        return "";
    }

    function add(id) {
        const status = editStatus();
        if (status) return status;
        const entry = catalogById[id];
        if (typeof id !== "string" || !entry) return "unknown-layout";
        if (configuredLayouts.some(pair => pair.id === id)) return "duplicate";
        if (current.length === 4) return "limit";
        return save(current.concat([{ layout: entry.layout, variant: entry.variant }]));
    }

    function remove(id, index) {
        const status = editStatus();
        if (status) return status;
        const position = index ?? configuredLayouts.findIndex(pair => pair.id === id);
        if (!Number.isInteger(position) || configuredLayouts[position]?.id !== id) return "unknown-layout";
        if (current.length === 1) return "last-layout";
        return save(current.filter((_, offset) => offset !== position));
    }

    function reset() {
        if (busy) return "busy";
        if (!Options.ready) return "unavailable";
        return Options.unset("keyboardLayouts") ? "" : "save";
    }

    function save(pairs) {
        return Options.set("keyboardLayouts", pairs) ? "" : "save";
    }

    function setRepeatPreset(preset) {
        if (preset !== "default" && !Options.valid("keyboardRepeat", preset)) return "invalid";
        if (!repeatReady) return "unavailable";
        if (repeatBusy) return "busy";
        if (preset === repeatPreset && !Options.error) {
            SettingsApply.retry("keyboardRepeat");
            return "";
        }
        const accepted = preset === "default" ? Options.unset("keyboardRepeat")
            : Options.set("keyboardRepeat", preset);
        return accepted ? "" : "save";
    }

    function repeatScript(preset) {
        const restoring = preset === "default";
        const selection = preset === "slow" ? "20, 600" : preset === "fast" ? "40, 250"
            : "saved[rateKey], saved[delayKey]";
        return `
            local rateKey, delayKey = "input.repeat_rate", "input.repeat_delay"
            local rate, delay = ${selection}
            if rate ~= nil or delay ~= nil then
                local oldRate, oldDelay = hl.get_config(rateKey), hl.get_config(delayKey)
                local function integer(value)
                    return type(value) == "number" and value % 1 == 0
                end
                assert(integer(oldRate) and integer(oldDelay) and integer(rate) and integer(delay),
                    "invalid keyboard repeat pair")
                if saved[rateKey] == nil then
                    saved[rateKey], saved[delayKey] = oldRate, oldDelay
                end
                if oldRate ~= rate or oldDelay ~= delay then
                    hl.config({ input = { repeat_rate = rate, repeat_delay = delay } })
                end
                assert(hl.get_config(rateKey) == rate and hl.get_config(delayKey) == delay,
                    "keyboard repeat readback mismatch")
                if ${restoring} then
                    saved[rateKey], saved[delayKey] = nil, nil
                end
            end
        `;
    }

    function makeOverride(pairs) {
        const layouts = pairs.map(pair => pair.layout).join(",");
        const variants = pairs.map(pair => pair.variant).join(",");
        return {
            beforeEval: [helper, "validate", layouts, variants],
            script: layoutScript([layouts, variants])
        };
    }

    function layoutScript(values) {
        // Only validated ASCII XKB names, commas and empty variants are embedded.
        const selection = values ? JSON.stringify(values[0]) + ", " + JSON.stringify(values[1])
            : "saved[layoutKey], saved[variantKey]";
        return `
            local layoutKey, variantKey = "input.kb_layout", "input.kb_variant"
            local layout, variant = ${selection}
            if layout ~= nil then
                local file, err = hl.get_config("input.kb_file")
                assert(file == "", err or "custom XKB keymap")
                local oldLayout = baseline(layoutKey)
                local oldVariant = baseline(variantKey)
                assert(type(oldLayout) == "string" and type(oldVariant) == "string")
                if hl.get_config(layoutKey) ~= layout or hl.get_config(variantKey) ~= variant then
                    hl.config({ input = { kb_layout = layout, kb_variant = variant } })
                end
                assert(hl.get_config(layoutKey) == layout and hl.get_config(variantKey) == variant,
                    "keyboard layout readback mismatch")
                if ${values === null} then
                    saved[layoutKey], saved[variantKey] = nil, nil
                end
            end
        `;
    }

    Process {
        id: catalogWorker
        command: [root.helper, "catalog"]
        stdout: StdioCollector { id: catalogOutput }
        onExited: (code, status) => {
            try {
                if (code !== 0 || status !== 0) throw new Error("Catalog query failed");
                const entries = JSON.parse(catalogOutput.text);
                const byId = Object.create(null);
                for (const entry of entries) byId[entry.id] = entry;
                root.catalogById = byId;
                root.catalog = entries;
            } catch (_) {
                root.catalogError = "catalog";
            }
        }
    }

    Process {
        id: readWorker
        command: [root.helper, "read"]
        stdout: StdioCollector { id: readOutput }
        onExited: (code, status) => {
            if (!root.readPending) {
                try {
                    if (code !== 0 || status !== 0) throw new Error("Readback failed");
                    const config = JSON.parse(readOutput.text);
                    root.customFile = config.kb_file !== "";
                    root.current = root.parse(config);
                    root.readError = "";
                } catch (_) {
                    root.readError = "query";
                }
            }
            root.read();
        }
    }
}
