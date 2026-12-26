pragma Singleton
import QtQuick
import Quickshell

// One layout for every output. Screen geometry and drag previews belong to the bar.
Singleton {
    readonly property var defaults: ({
        left: ["mark", "search", "workspaces", "appName", "tray", "media"],
        centre: ["clock"],
        right: ["inUse", "stats", "layout", "network", "bluetooth", "sound", "battery", "notices", "control"],
        removed: ["weather"]   // it asks the network: only for who puts it in the bar
    })
    readonly property var zones: Object.keys(defaults)
    readonly property var layout: normalized(file.current)
    readonly property list<string> left: layout.left
    readonly property list<string> centre: layout.centre
    readonly property list<string> right: layout.right
    readonly property list<string> removed: layout.removed
    readonly property bool ready: file.ready
    readonly property bool saving: file.saving
    readonly property string error: file.error

    ChoicesFile {
        id: file
        path: Quickshell.env("HOME") + "/.config/sula/bar-layout.json"
    }

    // First valid occurrence wins. Missing and newly introduced modules
    // return to their home zone without disturbing the saved relative order.
    function normalized(data) {
        const result = {};
        const missing = defaults.left.concat(defaults.centre, defaults.right, defaults.removed);
        for (const zone of zones) {
            result[zone] = [];
            if (!Array.isArray(data[zone])) continue;
            for (const name of data[zone]) {
                const index = missing.indexOf(name);
                if (index < 0 || (zone === "removed" && name === "mark")) continue;
                result[zone].push(name);
                missing.splice(index, 1);
            }
        }
        for (const zone of zones) {
            for (const name of defaults[zone]) {
                if (!missing.includes(name)) continue;
                if (name === "mark") result.left.unshift(name);
                else if (name === "inUse") result[zone].unshift(name);   // at the inner end: it comes and goes without moving the others
                else {   // before the first of those that come after it from the start
                    const after = defaults[zone].slice(defaults[zone].indexOf(name) + 1);
                    const at = result[zone].findIndex(other => after.includes(other));
                    result[zone].splice(at < 0 ? result[zone].length : at, 0, name);
                }
            }
        }
        return result;
    }

    function isPlaced(name) {
        return left.includes(name) || centre.includes(name) || right.includes(name);
    }

    // Index in the destination after lifting the module. Omit to append.
    function move(name, zone, index) {
        if (!zones.includes(zone) || (zone === "removed" && name === "mark")) return false;
        const next = normalized(file.current);
        const source = zones.find(key => next[key].includes(name));
        if (!source) return false;
        next[source].splice(next[source].indexOf(name), 1);
        const target = next[zone];
        if (index === undefined) index = target.length;
        if (!Number.isInteger(index) || index < 0 || index > target.length) return false;
        target.splice(index, 0, name);
        return file.save(next);
    }

    function remove(name) { return move(name, "removed"); }
    function reset() { return file.save(defaults); }
}
