pragma Singleton

import Quickshell
import qs.services

// What the Input page sets of the touchpad.
Singleton {
    readonly property bool ready: Options.ready && InputDevices.hardwareReady && InputDevices.ready
    readonly property bool hasTouchpad: InputDevices.hardwareReady && InputDevices.hasTouchpad
    readonly property bool busy: Options.saving || SettingsApply.busy || InputDevices.busy
    readonly property string error: Options.error || InputDevices.error

    readonly property var fields: ({
        naturalScroll: { key: "natural_scroll", owner: "touchpadNaturalScroll" },
        tapToClick: { key: "tap_to_click", owner: "touchpadTapToClick" },
        disableWhileTyping: { key: "disable_while_typing", owner: "touchpadDisableWhileTyping" }
    })

    function acquire() {
        return InputDevices.acquire();
    }

    function refresh() {
        InputDevices.refresh();
    }

    function value(id) {
        if (!Object.prototype.hasOwnProperty.call(fields, id)) return undefined;
        return InputDevices.globals["touchpad." + fields[id].key];
    }

    function available(id) {
        return ready && hasTouchpad && typeof value(id) === "boolean";
    }

    function savedValue(id) {
        if (!Object.prototype.hasOwnProperty.call(fields, id)) return undefined;
        return Options.stored(fields[id].owner);
    }

    function applyError(id) {
        if (!Object.prototype.hasOwnProperty.call(fields, id)) return "";
        return SettingsApply.errors[fields[id].owner] ?? "";
    }

    function set(id, wanted) {
        if (!Object.prototype.hasOwnProperty.call(fields, id) || typeof wanted !== "boolean") return "invalid";
        if (busy) return "busy";
        if (!available(id)) return "unavailable";
        const owner = fields[id].owner;
        if (wanted === savedValue(id) && !Options.error) {
            SettingsApply.retry(owner);
            return "";
        }
        return Options.set(owner, wanted) ? "" : "save";
    }

    function reset(id) {
        if (!Object.prototype.hasOwnProperty.call(fields, id)) return "invalid";
        if (Options.saving || SettingsApply.busy) return "busy";
        if (!Options.ready) return "unavailable";
        const owner = fields[id].owner;
        if (savedValue(id) === undefined && !Options.error) {
            SettingsApply.retry(owner);
            return "";
        }
        return Options.unset(owner) ? "" : "save";
    }

    function overrideScript(id) {
        const field = fields[id];
        const value = savedValue(id);
        const restoring = value === undefined;
        const wanted = restoring ? "saved[key]" : value ? "true" : "false";
        return `
            local key = "input.touchpad.${field.key}"
            local wanted = ${wanted}
            if wanted ~= nil then
                local current = hl.get_config(key)
                assert(type(current) == "boolean", "invalid touchpad readback")
                if saved[key] == nil then saved[key] = current end
                if current ~= wanted then
                    hl.config({ input = { touchpad = { ${field.key} = wanted } } })
                end
                assert(hl.get_config(key) == wanted, "touchpad readback mismatch")
                if ${restoring} then saved[key] = nil end
            end
        `;
    }
}
