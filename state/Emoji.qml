pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common
import qs.services
import "search.js" as Find

// The emoji and other symbols (Unicode's, in names/), in the launcher's field and glass, as the clipboard history.
// With nothing written: the most used, then all of them by group. Read when it opens and dropped as it closes.
Singleton {
    id: emoji
    readonly property bool open: Launch.open && Launch.mode === "emoji"
    property bool typed: false   // it came from a ":" in the launcher, which stays in the field; deleting it goes back
    property string query: ""
    readonly property string completion: ""
    property int selected: 0
    readonly property int unfolded: -1
    readonly property var current: results[selected] ?? null
    readonly property int columns: Math.floor((Theme.launcherWidth - 16) / Theme.launcherRow)

    property var groups: []    // [{ name, items: [{ text, name, tone, symbol, words }] }]
    property var results: []   // the items, one after the other
    property var rows: []      // as they are drawn: { name } over a group, or { from, count } of the results

    function toggle() {
        if (open) Launch.close();
        else begin("", false);
    }
    function begin(text, byTyping) {
        load();
        typed = byTyping;
        query = text;
        update();
        Launch.show("emoji");
    }
    function forget() {
        if (open) return;
        groups = [];
        results = [];
        rows = [];
    }
    function load() {
        if (groups.length > 0) return;
        const list = Names.parse("emoji.json");
        if (!list) return;
        const words = Names.languages.map(language => Names.read("emoji/" + language).split("\n"));
        let line = 0;
        groups = list.groups.map(group => ({
            name: group.name,
            items: group.items.map(([text, name, tone]) => {
                const own = words.map(lines => lines[line] ?? "").filter(text => text);
                line++;
                return { text: text, name: name, tone: tone ?? 0, symbol: group.symbols === true, starts: own, words: " " + own.join(" ") };
            })
        }));
    }

    // Finding

    function type(text) {
        if (text === query) return;
        if (typed && !text.startsWith(":")) { Launch.back(text); return; }
        query = text;
        update();
    }
    function update() {
        const wanted = Find.plain(query.replace(/^:/, "").trim());
        const found = [], drawn = [];
        const add = (name, items) => {
            if (name && items.length > 0) drawn.push({ name: name });
            for (let i = 0; i < items.length; i += columns) drawn.push({ from: found.length + i, count: Math.min(columns, items.length - i) });
            for (const item of items) found.push(item);
        };
        if (wanted) add("", search(wanted));
        else {
            add("Most used", often().slice(0, columns));
            for (const group of groups) add(group.name, group.items);
        }
        selected = 0;
        rows = drawn;
        results = found;
    }
    // Every word written starts one of its own. In a script without spaces, it may be anywhere in one.
    function search(text) {
        const parts = text.split(/\s+/).map(part => /[\u2e80-\uffff]/.test(part) ? part : " " + part);
        const now = Date.now(), found = [];
        for (const group of groups) for (const item of group.items) {
            if (!parts.every(part => item.words.includes(part))) continue;
            let points = Math.min(3, Find.weight(saved.used[item.text], now));
            for (const own of item.starts) {   // its name comes first
                if (own === text || own.startsWith(text + " ")) points = Math.max(points, 6);
                else if (own.startsWith(text)) points = Math.max(points, 4);
            }
            if (Find.plain(item.name) === text) points += 6;
            found.push({ item: item, points: points, at: found.length });
        }
        return found.sort((a, b) => b.points - a.points || a.at - b.at).map(f => f.item);
    }
    function often() {
        const now = Date.now(), all = {};
        for (const group of groups) for (const item of group.items) if (item.text in saved.used) all[item.text] = item;
        return Object.values(all).sort((a, b) => Find.weight(saved.used[b.text], now) - Find.weight(saved.used[a.text], now));
    }

    // Moving

    function select(index) { selected = index; }
    property bool keyed: false   // while the keyboard moves it (see Launch)
    function go(index) {
        keyed = true;
        select(index);
        keyed = false;
    }
    function across(step) { if (results.length > 0) go(Math.max(0, Math.min(results.length - 1, selected + step))); }
    function rowOf(index) { return rows.findIndex(row => row.count && index >= row.from && index < row.from + row.count); }
    function move(step) {
        const now = rowOf(selected);
        if (now < 0) return;
        let next = now + step;
        while (rows[next] && !rows[next].count) next += step;   // over the names of the groups
        if (rows[next]) go(rows[next].from + Math.min(rows[next].count - 1, selected - rows[now].from));
    }
    signal offered()   // the Menu key: the menu of the one selected
    function offer() { if (current) offered(); }
    function canUnfold() { return false; }
    function unfold() {}
    function fold() {}

    // Skin tones: each emoji keeps its own (Pedro, 2026-12-24)

    readonly property var tones: ({ "Default": "", "Light": "\u{1F3FB}", "Medium light": "\u{1F3FC}", "Medium": "\u{1F3FD}", "Medium dark": "\u{1F3FE}", "Dark": "\u{1F3FF}" })
    function toned(item, tone) {
        if (!tone || !item.tone) return item.text;
        if (item.tone === 2) return item.text.replace(/[\u{1F468}\u{1F469}\u{1F9D1}]/gu, person => person + tone);
        return item.text.replace(/^(.)\uFE0F?/u, (whole, first) => first + tone);
    }
    function shown(item) { return toned(item, saved.tones[item.text] ?? ""); }
    function toneOf(item) { return Object.keys(tones).find(name => tones[name] === (saved.tones[item.text] ?? "")) ?? "Default"; }
    function setTone(item, name) {
        const now = Object.assign({}, saved.tones);
        if (tones[name]) now[item.text] = tones[name];
        else delete now[item.text];
        saved.keep({ used: saved.used, tones: now });
    }

    function chooseItem(item, paste) {
        const at = results.indexOf(item);
        if (at < 0) return;
        select(at);
        choose(paste);
    }
    // Copies it, as the clipboard history does; with `paste`, also into the window in use.
    function choose(paste) {
        const item = current;
        if (!item) return;
        Cove.tap();
        const now = Date.now();
        Quickshell.clipboardText = shown(item);
        saved.keep({ used: Object.assign({}, saved.used, { [item.text]: { count: Find.weight(saved.used[item.text], now) + 1, time: now } }), tones: saved.tones });
        Launch.close();
        if (paste) Clipboard.paste();
    }

    FileView {
        id: saved
        property var used: ({})
        property var tones: ({})
        path: Quickshell.env("HOME") + "/.config/sula/emoji"
        blockLoading: true
        printErrors: false
        function keep(all) {
            used = all.used;
            tones = all.tones;
            setText(JSON.stringify(all) + "\n");
        }
    }
    Component.onCompleted: {
        try {
            const all = JSON.parse(saved.text());
            saved.used = all.used ?? {};
            saved.tones = all.tones ?? {};
        } catch (e) {}   // the first time, there is none
    }
}
