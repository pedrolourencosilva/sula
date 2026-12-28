pragma Singleton
import QtQuick
import Quickshell
import qs.common.options
import "search.js" as Find

// All the shortcuts of sula with their keys, by group, in the launcher's field and glass, as the clipboard history. Only to look
// at: they are changed in the settings. What is written leaves those with it in their name, their group or their keys.
Singleton {
    id: sheet
    readonly property bool open: Launch.open && Launch.mode === "shortcuts"
    property string query: ""
    readonly property string completion: ""
    readonly property var current: null
    readonly property int selected: 0
    readonly property int unfolded: -1

    readonly property var groups: {   // [{ name, lines: [{ name, keys }] }]
        if (!open && !kept) return [];
        const parts = Find.plain(query).split(/[\s+]+/).filter(part => part);
        return Shortcuts.groups.map(group => ({
            name: group.name,
            lines: group.ids.filter(id => id in Shortcuts.names).map(id => ({ name: Shortcuts.names[id], keys: Shortcuts.keysOf(id) || (Shortcuts.unsure(id) ? "Unknown" : "None") }))
                .filter(line => { const text = Find.plain(line.name + " " + group.name + " " + line.keys); return parts.every(part => text.includes(part)); })
        })).filter(group => group.lines.length > 0);
    }
    property bool kept: false   // while the list still fades out

    function show() {
        query = "";
        kept = true;
        Shortcuts.reread();
        Launch.show("shortcuts");
    }
    function forget() { if (!open) kept = false; }
    function type(text) { query = text; }
    signal scrolled(int step)
    function move(step) { scrolled(step); }
    function choose() {}
    function canUnfold() { return false; }
    function unfold() {}
    function fold() {}
}
