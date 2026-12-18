pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property bool transparency: Options.stored("windowTransparency") ?? true
    // Reduce transparency (Pedro, 2026-12-18) draws the windows solid while it is on; the choice stays saved.
    readonly property bool appliedTransparency: transparency && !Accessibility.reduceTransparency
    readonly property bool transparencySet: Options.isSet("windowTransparency")
    readonly property var transparencyReadback: {
        const values = SettingsApply.results.windowTransparency;
        if (!values || Boolean(values[0]) === appliedTransparency) return null;
        return {
            overridden: Boolean(values[0]),
            configuredActive: values[1],
            configuredInactive: values[2],
            active: values[3],
            inactive: values[4]
        };
    }
    readonly property string transparencyError: SettingsApply.errors.windowTransparency ?? ""

    readonly property bool blur: Options.stored("windowBlur") ?? true
    readonly property bool appliedBlur: blur && !Accessibility.reduceTransparency
    readonly property bool blurSet: Options.isSet("windowBlur")
    readonly property string blurError: SettingsApply.errors.windowBlur ?? ""
    readonly property var blurOverridden: {
        const values = SettingsApply.results.windowBlur;
        if (!values || Boolean(values[0]) === appliedBlur) return null;
        return Boolean(values[0]);
    }

    function setTransparency(enabled) {
        return Options.set("windowTransparency", enabled);
    }

    function resetTransparency() {
        return Options.unset("windowTransparency");
    }

    function setBlur(enabled) {
        return Options.set("windowBlur", enabled);
    }

    function resetBlur() {
        return Options.unset("windowBlur");
    }

    readonly property string blurScript: `
        local wanted = ${!appliedBlur}
        if wanted and not sula_app_window_no_blur then
            sula_app_window_no_blur = assert(hl.window_rule({
                name = "sula-app-window-no-blur",
                match = { class = "negative:^org[.]quickshell$" },
                no_blur = true
            }))
        end
        local rule = sula_app_window_no_blur
        if rule and rule:is_enabled() ~= wanted then
            rule:set_enabled(wanted)
        end
        local overridden = rule ~= nil and rule:is_enabled()
        assert(overridden == wanted, "app window blur rule readback mismatch")
        result = overridden and "sula-applied:[1]" or "sula-applied:[0]"
    `

    readonly property string transparencyScript: `
        local activeKey = "decoration.active_opacity"
        local inactiveKey = "decoration.inactive_opacity"
        local function opacity(key)
            local value, err = hl.get_config(key)
            assert(type(value) == "number", err or key)
            return value
        end

        local overridden = ${!appliedTransparency}
        local configuredActive, configuredInactive
        if overridden then
            configuredActive = baseline(activeKey)
            configuredInactive = baseline(inactiveKey)
        else
            configuredActive = saved[activeKey] or opacity(activeKey)
            configuredInactive = saved[inactiveKey] or opacity(inactiveKey)
        end
        assert(type(configuredActive) == "number" and type(configuredInactive) == "number")

        local wantedActive = overridden and 1 or configuredActive
        local wantedInactive = overridden and 1 or configuredInactive
        if overridden or saved[activeKey] ~= nil or saved[inactiveKey] ~= nil then
            hl.config({ decoration = {
                active_opacity = wantedActive,
                inactive_opacity = wantedInactive
            } })
        end
        local active, inactive = opacity(activeKey), opacity(inactiveKey)
        assert(active == wantedActive and inactive == wantedInactive, "opacity readback mismatch")
        if not overridden then
            saved[activeKey], saved[inactiveKey] = nil, nil
        end
        result = string.format("sula-applied:[%d,%.17g,%.17g,%.17g,%.17g]",
            overridden and 1 or 0, configuredActive, configuredInactive, active, inactive)
    `
}
