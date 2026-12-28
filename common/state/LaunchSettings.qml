import QtQuick
import Quickshell
import qs.common
import "search.js" as Find

// The settings, for the launcher: all of them after ">", and a few among the apps. They are what the search of the settings
// itself finds (SettingsIndex), loaded with the first letter and gone when the launcher closes.
Scope {
    id: settings
    required property LaunchUses uses
    property bool wanted: false
    property bool searching: false   // after ">"
    readonly property bool ready: index.item !== null
    signal arrived()

    readonly property var all: (index.item?.rows ?? []).map(Find.prepare)
    readonly property var findable: (index.item?.findable ?? []).map(Find.prepare)
    readonly property string findableIds: findable.map(f => f.entry.id).join("\n")
    property var matched: []   // those with the words written, that this machine may not have
    readonly property string fitting: matched.map(entry => index.item?.fit(entry) ? entry.id : "").join("\n")

    onSearchingChanged: if (index.item) index.item.searching = searching
    LazyLoader {
        id: index
        active: settings.wanted
        source: Qt.resolvedUrl("../../modules/settings/SettingsIndex.qml")
        onItemChanged: {
            if (!item) return;
            item.support.pages = false;
            item.searching = settings.searching;
            settings.arrived();
        }
    }

    // After ">". With no text: those used the most, then the pages.
    function search(text) {
        const all = findable.map(f => f.entry);
        const used = {};
        for (const entry of all) used[entry.id] = uses.known[">" + entry.id];
        let entries;
        if (text) entries = Find.find(findable, text, used, Date.now());
        else {
            const often = Find.find(findable, "", used, Date.now()).slice(0, 4);
            entries = [...often, ...all.filter(entry => entry.genericName === "" && !often.includes(entry))];
        }
        if (entries.length === 0) return index.item ? [{ kind: "none", title: "No results", glyph: Icons.search }] : [];
        return entries.map(entry => {
            const toggle = index.item.switchOf(entry.id);
            const twice = entries.some(other => other !== entry && other.name === entry.name);
            return { kind: "setting", title: entry.name, entry: entry, glyph: entry.icon, toggle: toggle, detail: toggle && !twice ? "" : entry.genericName };
        });
    }

    // Among the apps: at most four, with their points. `covered`: the ids of those that an action already found does better.
    function among(text, covered) {
        if (text.length < 3 || !index.item) { matched = []; return []; }
        const now = Date.now();
        const points = (one, i) => one.entry.id.startsWith("Shortcut ") ? 0   // their card is enough here
            : Math.max(0, Find.scoreSetting(one, text) - i / 1000);
        const found = Find.best(all.map((one, i) => ({ entry: one.entry, points: points(one, i) })), 12);
        index.item.want(found.map(m => m.entry));
        matched = found.map(m => m.entry);
        const shown = found.map(m => ({ points: uses.worth(m.points, ">" + m.entry.id, now), entry: index.item.fit(m.entry) }))
            .filter(m => m.entry && !covered.includes(m.entry.id) && (m.entry.card === m.entry.id || !found.some(other => other.entry.id === m.entry.card)))
            .slice(0, 4);
        const where = m => {
            const twice = shown.some(other => other !== m && other.entry.name === m.entry.name);
            if (m.entry.open || twice) return m.entry.genericName;
            return m.entry.category ? "Settings · " + m.entry.category : "Settings";
        };
        return shown.map(m => ({ points: m.points, make: () => ({
            kind: "setting", title: m.entry.name, entry: m.entry,
            glyph: m.entry.id === "Keyboard shortcuts" ? Icons.tune : m.entry.icon,   // beside the action that shows them, with the same symbol
            toggle: index.item.switchOf(m.entry.id), detail: where(m)
        }) }));
    }
}
