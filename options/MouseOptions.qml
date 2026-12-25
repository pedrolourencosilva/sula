pragma Singleton

import Quickshell
import qs.services

// What the Input page sets of the mouse.
Singleton {
    readonly property bool ready: Options.ready && InputDevices.hardwareReady && InputDevices.ready
    readonly property bool available: ready && InputDevices.hasMouse && typeof naturalScroll === "boolean"
    readonly property bool busy: Options.saving || SettingsApply.busy || InputDevices.busy
    readonly property string error: Options.error || (SettingsApply.errors.mouseScroll ?? "")
        || InputDevices.error

    readonly property var naturalScroll: InputDevices.globals.natural_scroll
    readonly property var savedNaturalScroll: Options.stored("mouseNaturalScroll")
    readonly property string scrollOverride: scrollScript(savedNaturalScroll)

    function acquire() {
        return InputDevices.acquire();
    }

    function refresh() {
        InputDevices.refresh();
    }

    function setNaturalScroll(value) {
        if (!Options.valid("mouseNaturalScroll", value)) return "invalid";
        if (busy) return "busy";
        if (!available) return "unavailable";
        if (value === savedNaturalScroll && !Options.error) {
            SettingsApply.retry("mouseScroll");
            return "";
        }
        return Options.set("mouseNaturalScroll", value) ? "" : "save";
    }

    function reset() {
        if (Options.saving || SettingsApply.busy) return "busy";
        if (!Options.ready) return "unavailable";
        if (savedNaturalScroll === undefined && !Options.error) {
            SettingsApply.retry("mouseScroll");
            return "";
        }
        return Options.unset("mouseNaturalScroll") ? "" : "save";
    }

    function scrollScript(value) {
        const restoring = value === undefined;
        const wanted = restoring ? "saved[key]" : value ? "true" : "false";
        return `
            local key = "input.natural_scroll"
            local wanted = ${wanted}
            if wanted ~= nil then
                local current = hl.get_config(key)
                assert(type(current) == "boolean", "invalid natural scrolling readback")
                if saved[key] == nil then saved[key] = current end
                if current ~= wanted then
                    hl.config({ input = { natural_scroll = wanted } })
                end
                assert(hl.get_config(key) == wanted, "natural scrolling readback mismatch")
                if ${restoring} then saved[key] = nil end
            end
        `;
    }
}
