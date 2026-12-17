pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property bool transparency: Options.stored("windowTransparency") ?? true
    readonly property bool transparencySet: Options.isSet("windowTransparency")
    readonly property var transparencyReadback: {
        const values = SettingsApply.results.windowTransparency;
        if (!values || Boolean(values[0]) === transparency) return null;
        return {
            overridden: Boolean(values[0]),
            configuredActive: values[1],
            configuredInactive: values[2],
            active: values[3],
            inactive: values[4]
        };
    }
    readonly property string transparencyError: SettingsApply.errors.windowTransparency ?? ""

    function setTransparency(enabled) {
        return Options.set("windowTransparency", enabled);
    }

    function resetTransparency() {
        return Options.unset("windowTransparency");
    }

    readonly property string transparencyScript: `
        local activeKey = "decoration.active_opacity"
        local inactiveKey = "decoration.inactive_opacity"
        local function opacity(key)
            local value, err = hl.get_config(key)
            assert(type(value) == "number", err or key)
            return value
        end

        local overridden = ${!transparency}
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
        result = string.format("kyma-applied:[%d,%.17g,%.17g,%.17g,%.17g]",
            overridden and 1 or 0, configuredActive, configuredInactive, active, inactive)
    `
}
