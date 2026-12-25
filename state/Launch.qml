pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.options
import qs.services
import "calc.js" as Calc
import "units.js" as Units
import "search.js" as Find

// The launcher: where it is open, what it found and what is selected. It searches the apps, what sula itself does (Actions) and,
// a little, the settings; ">" first searches the settings, "/" files, "?" the web and ":" the emoji (Emoji), and a sum or a measure ("10 km") shows its result. The clipboard history
// (Clipboard) opens in the same place, with the same field.
Singleton {
    id: launch

    property string screenName: ""   // "" = closed
    readonly property bool open: screenName !== ""
    property string mode: "apps"     // or "clipboard", "emoji" or "wallpapers"
    readonly property var source: mode === "clipboard" ? Clipboard : mode === "emoji" ? Emoji : mode === "wallpapers" ? Wallpapers : launch   // what the field searches

    readonly property var prefixes: [   // shown under the apps until something is written
        { key: ">", name: "Settings" }, { key: "/", name: "Files" }, { key: "?", name: "Web" }, { key: ":", name: "Emoji" }
    ]

    property var menu: null   // the right click menu that is open over it: the arrows are its own (LauncherField)
    property string query: ""
    property var results: []
    property int selected: 0
    property int unfolded: -1   // the result whose lines show: the windows of an open app, and its actions
    property int action: -1     // the line selected, or the app itself
    readonly property var current: results[selected] ?? null
    // The rest of the name, when the text is the start of it.
    readonly property string completion: query !== "" && current?.kind === "app"
        && current.title.toLowerCase().startsWith(query.toLowerCase()) ? current.title.slice(query.length) : ""

    function toggle(on) {   // `on`: the screen where it was clicked; without it, the focused one
        if (open && mode === "apps") { close(); return; }
        query = "";
        Actions.look();
        update();
        show("apps", on);
    }
    property bool over: false   // it opened with a menu out, which goes
    function show(what, on) {   // opens it, or turns one into the other
        pause.stop();
        finder.running = false;
        mode = what;
        if (open) { Cove.tap(); return; }
        const name = on ?? Hyprland.focusedMonitor?.name;
        const screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0];
        if (!screen) return;
        Cove.toggle(true);
        over = Menus.host !== launch && Menus.host?.open === true;
        Menus.opened(launch);
        screenName = screen.name;
    }
    // From the field, when its window loses the keyboard while open: the pointer went to another
    // screen and Hyprland gave it to the window there, with the grab still on.
    signal keyboardLost()

    function close() {
        screenName = "";
        pause.stop();
        finder.running = false;
        settings.wanted = false;
        matched = [];
    }
    Connections {   // the screen was unplugged
        target: Quickshell
        function onScreensChanged() { if (!Quickshell.screens.some(s => s.name === launch.screenName)) launch.close(); }
    }

    // Searching

    readonly property var apps: DesktopEntries.applications.values.map(Find.prepare)
    onAppsChanged: if (open && !/^[>\/?]/.test(query)) update()   // installed or removed meanwhile
    function type(text) {
        if (text === query) return;
        if (text.startsWith(":")) {   // what follows is searched there
            Emoji.begin(text, true);
            return;
        }
        query = text;
        update();
    }
    function back(text) {   // from the emoji, with the ":" deleted
        query = text;
        update();
        show("apps");
    }
    // Sums and measures need no prefix, so nothing shows that they are there: found by name, it shows some, and one chosen is
    // written in the field (Pedro, 2026-12-24).
    property bool exampling: false
    function showExamples() {
        const answer = text => {
            const sum = Calc.calculate(text);
            return sum !== null ? String(sum) : Units.find(text, units())?.[0]?.text ?? "";
        };
        list(["12 × 8 + 4", "80 + 20%", "10 km in miles"].map(text => ({ kind: "example", title: text, detail: answer(text), glyph: Icons.calculate })));
        exampling = true;
    }
    function update() {
        pause.stop();
        exampling = false;
        const rest = query.slice(1).trim();
        if (query.trim()) settings.wanted = true;   // from the first letter, to be there by the third
        if (settings.item) settings.item.searching = query.startsWith(">");
        if (!query.startsWith(">")) matched = [];
        if (query.startsWith(">")) {
            list(findSettings(rest));
        } else if (query.startsWith("/")) {
            if (rest.length > 1) pause.restart();   // what was there stays until the files come
            else list([...named(), { kind: "none", title: "Search files", glyph: Icons.file }]);
        } else if (query.startsWith("?")) {
            list([...named(), { kind: rest ? "web" : "none", title: "Search the web", detail: rest, glyph: Icons.globe, text: rest }]);
        } else {
            list(findApps());
            // Found by the title of a window alone: its menu is out already, at it.
            const text = Find.plain(query.trim());
            if (current?.windows > 0 && Find.titleAt([Find.plain(current.lines[current.first].window.title)], text) === 0
                && Find.score(Find.prepare(current.entry), text) < 50) unfold();
        }
    }
    function list(found) {
        unfolded = -1;
        action = -1;
        selected = 0;
        results = found;
    }
    function appResult(entry) {
        const own = windowsOf(entry.id);
        const lines = own.map(window => ({ kind: "window", title: Find.shortTitle(window.title, entry.name) || entry.name, detail: placeOf(window), window: window }))
            .concat((entry.actions ?? []).map(action => ({ kind: "action", title: action.name, action: action })));
        if (Options.dockEnabled && Dock.entries[entry.id]) lines.push({ kind: "pin", title: Dock.pinned.includes(entry.id) ? "Unpin from Dock" : "Pin to Dock" });
        // Every open app ends in a way to open another; many have their own.
        if (own.length > 0 && entry.command?.length > 0 && !(entry.actions ?? []).some(a => /^new[-_ ]?(empty[-_ ]?)?window$/i.test(a.id) || /^new (empty )?window$/i.test(a.name)))
            lines.push({ kind: "new", title: "New window" });
        const text = Find.plain(query.trim());
        return {
            kind: "app", title: entry.name, entry: entry, lines: lines, windows: own.length, glyph: Icons.apps,
            detail: own.length === 0 ? "" : own.length === 1 ? "1 window" : own.length + " windows",
            first: Math.max(0, Find.titleAt(own.map(w => Find.plain(w.title)), text)),   // where its menu starts
            icon: entry.running ? Dock.icon(entry.id) : entry.icon ? iconOf(entry.icon) : ""
        };
    }
    // The last used first
    function windowsOf(id) {
        const own = Dock.windows(id);
        return own.length < 2 ? own : [...Dock.recent.filter(w => own.includes(w)), ...own.filter(w => !Dock.recent.includes(w))];
    }
    function placeOf(window) {
        const workspace = Hyprland.toplevels.values.find(w => w.wayland === window)?.workspace;
        if (!workspace) return "";
        return workspace.name.startsWith("special") ? "Scratchpad" : /^\d+$/.test(workspace.name) ? "Workspace " + workspace.name : workspace.name;
    }
    // Open, with no entry in the menu of the apps: sula's settings, a program started by hand.
    function unlisted() {
        const listed = new Set(apps.map(app => app.entry.id));
        return Object.keys(Dock.running).filter(key => !listed.has(key)).map(key => {
            const entry = Dock.entry(key);
            return Find.prepare({ id: key, name: Dock.name(key), running: true, actions: entry?.actions ?? [], command: entry?.command ?? [],
                workingDirectory: entry?.workingDirectory ?? "", runInTerminal: entry?.runInTerminal ?? false });
        });
    }
    function iconOf(name) { return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, true); }
    // The apps whose own name starts with "/" or "?", if any.
    function named() {
        const text = Find.plain(query);
        return apps.filter(app => app.name.startsWith(text)).slice(0, 2).map(app => appResult(app.entry));
    }
    // Before anything is written: the most used, then those open now, then all the others.
    function suggested() {
        const open = ToplevelManager.toplevels.values.map(w => DesktopEntries.heuristicLookup(w.appId)).filter(e => e && !e.noDisplay);
        const rest = apps.map(app => app.entry).sort((a, b) => a.name.localeCompare(b.name));
        const ids = new Set();
        return [...Find.find(apps, "", used, Date.now()), ...open, ...rest]
            .filter(entry => !ids.has(entry.id) && ids.add(entry.id));
    }
    function findApps() {
        const titles = {};
        if (query.trim()) for (const key in Dock.running) titles[key] = windowsOf(key).map(w => Find.plain(w.title));
        const text = Find.plain(query.trim());
        const list = text ? [...Find.rank([...apps, ...unlisted()], query, used, Date.now(), titles).map(m => ({ points: m.points, make: () => appResult(m.app.entry) })), ...findOwn(text)]
            .sort((a, b) => b.points - a.points).map(m => m.make()) : suggested().map(appResult);
        const sum = Calc.calculate(query);
        if (sum !== null) {
            const text = String(sum).replace(".", query.includes(",") ? "," : ".");
            return [{ kind: "sum", title: text, detail: "Copy", glyph: Icons.calculate, text: text }, ...list];
        }
        const measures = Units.looksLike(query) ? Units.find(query, units()) : null;
        if (measures) return [...measures.map(m => ({ kind: "sum", title: m.text, detail: m.asked ? "Copy" : m.name, glyph: Icons.calculate, text: m.text })), ...list];
        if (list.length === 0 && query.trim())
            return [{ kind: "none", title: "No results", detail: prefixes.map(p => p.key + " " + p.name.toLowerCase()).join("    "), glyph: Icons.search }];
        return list;
    }

    // What sula does and what can be set in it, by the same points as the apps. Few of each: the apps come first, and ">" has all.
    property var matched: []   // the settings with these words, that this machine may not have
    function findOwn(text) {
        if (text.length < 2 || /^[>\/?]/.test(text)) return [];
        const now = Date.now();
        const worth = (points, id) => points + Math.min(10, 3 * Math.log2(1 + Find.weight(used[id], now)));
        const best = (all, count) => all.filter(m => m.points > 0).sort((a, b) => b.points - a.points).slice(0, count);
        const actions = best(Actions.usable.map((action, i) => ({ action: action, points: Math.max(0, Find.scoreNames(action.phrases, text) - i / 100) })), 4).map(m => ({
            points: worth(m.points, "!" + m.action.id) - 5, action: m.action,
            make: () => ({ kind: "tool", title: m.action.name, action: m.action, glyph: m.action.icon, detail: Actions.keysOf(m.action) }) }));
        if (text.length < 3 || !settings.item) { matched = []; return actions; }
        const found = best(all.map((one, i) => ({ entry: one.entry, points: one.entry.id.startsWith("Shortcut ") ? 0   // their card is enough here
            : Math.max(0, Find.scoreSetting(one, text) - i / 1000) })), 12);
        settings.item.want(found.map(m => m.entry));
        matched = found.map(m => m.entry);
        const shown = found.map(m => ({ points: worth(m.points, ">" + m.entry.id), entry: settings.item.fit(m.entry) }))
            .filter(m => m.entry && !actions.some(a => a.action.instead?.includes(m.entry.id)) && !found.some(other => other.entry.id === m.entry.card)).slice(0, 4);
        return [...actions, ...shown.map(m => ({ points: m.points, make: () => ({
            kind: "setting", title: m.entry.name, entry: m.entry, glyph: m.entry.icon, toggle: settings.item.switchOf(m.entry.id),
            detail: m.entry.open || shown.some(other => other !== m && other.entry.name === m.entry.name) ? m.entry.genericName
                : m.entry.category ? "Settings · " + m.entry.category : "Settings" }) }))];
    }
    // What this machine has of them comes a little after, from the system
    readonly property string fitting: matched.map(entry => settings.item?.fit(entry) ? entry.id : "").join("\n") + "\n" + Actions.usable.map(action => action.id).join("\n")
    onFittingChanged: if (!query.startsWith(">")) Qt.callLater(refresh)

    // The settings, as their own search finds them. Made with the first letter, and gone when the launcher closes.
    LazyLoader {
        id: settings
        property bool wanted: false
        active: wanted
        source: Qt.resolvedUrl("../settings/SettingsIndex.qml")
        onItemChanged: {
            if (!item) return;
            item.support.pages = false;
            item.searching = launch.query.startsWith(">");
            launch.refresh();
        }
    }
    readonly property var all: (settings.item?.rows ?? []).map(Find.prepare)
    readonly property var found: (settings.item?.findable ?? []).map(Find.prepare)
    readonly property string foundIds: found.map(f => f.entry.id).join("\n")
    onFoundIdsChanged: if (query.startsWith(">")) refresh()   // the system answers little by little what it has
    // The same search again, with what was selected still selected and nothing scrolled.
    property bool refreshing: false
    function refresh() {
        if (!open || mode !== "apps" || exampling || !query.trim() || /^[\/?]/.test(query)) return;
        const same = result => result.kind + (result.entry?.id ?? result.action?.id ?? result.title);
        const id = current ? same(current) : "", out = unfolded === selected, line = action;
        const now = query.startsWith(">") ? findSettings(query.slice(1).trim()) : findApps();
        if (now.map(same).join("\n") === results.map(same).join("\n")) return;
        const at = now.findIndex(result => same(result) === id);
        refreshing = true;
        unfolded = -1;
        action = -1;
        results = now;
        selected = Math.max(0, at);
        if (out && at >= 0) { unfolded = at; action = line; }
        refreshing = false;
    }
    function findSettings(text) {
        const all = found.map(f => f.entry);
        const uses = {};
        for (const entry of all) uses[entry.id] = used[">" + entry.id];
        let entries;
        if (text) entries = Find.find(found, text, uses, Date.now());
        else {   // those used the most, then the pages
            const often = Find.find(found, "", uses, Date.now()).slice(0, 4);
            entries = [...often, ...all.filter(entry => entry.genericName === "" && !often.includes(entry))];
        }
        if (entries.length === 0) return settings.item ? [{ kind: "none", title: "No results", glyph: Icons.search }] : [];
        return entries.map(entry => {
            const toggle = settings.item.switchOf(entry.id);
            const twice = entries.some(other => other !== entry && other.name === entry.name);
            return { kind: "setting", title: entry.name, entry: entry, glyph: entry.icon, toggle: toggle, detail: toggle && !twice ? "" : entry.genericName };
        });
    }

    property var knownUnits: null
    function units() {   // the first measure reads their names
        if (!knownUnits) {
            const own = Names.languages.map(language => Names.parse("units/" + language + ".json"));
            knownUnits = Units.prepare(own.map(file => file ?? {}), Names.languages.find(l => l !== "en") ?? "en");
        }
        return knownUnits;
    }

    Timer { id: pause; interval: 120; onTriggered: launch.findFiles() }
    function findFiles() {
        const text = query.slice(1).trim();
        finder.running = false;
        finder.text = text;
        finder.command = ["sh", "-c", `
            fd=$(command -v fd || command -v fdfind)
            if [ -n "$fd" ]; then exec "$fd" -a -i -F --color never --max-results 200 -- "$1" "$HOME"
            else find "$HOME" -not -path '*/.*' -iname "*$1*" 2>/dev/null | head -n 200
            fi
        `, "sh", text];
        finder.running = true;
    }
    Process {
        id: finder
        property string text: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (!launch.open || launch.query.slice(1).trim() !== finder.text || !launch.query.startsWith("/")) return;
                const home = Quickshell.env("HOME");
                const found = Find.sortFiles(text.split("\n").filter(p => p), finder.text);
                const own = launch.named();
                launch.list(found.length + own.length === 0 ? [{ kind: "none", title: "No results", glyph: Icons.search }] : [...own, ...found.map(f => ({
                    kind: "file", title: f.name, path: f.path, glyph: f.path.endsWith("/") ? Icons.folder : Icons.file,
                    detail: f.path.replace(/\/[^/]*\/?$/, "").replace(home, "~")
                }))]);
            }
        }
    }

    // Choosing

    function offer() { if (unfolded === selected) fold(); else unfold(); }   // the Menu key
    function canUnfold(result) { return (result?.lines?.length ?? 0) > 0; }
    function unfold(byMouse) {
        if (!canUnfold(current)) return;
        unfolded = selected;
        action = byMouse ? -1 : current.first ?? 0;   // the pointer is still on the app
    }
    function fold() {
        unfolded = -1;
        action = -1;
    }
    function move(step) {
        const places = [];
        results.forEach((result, i) => {
            places.push([i, -1]);
            if (i === unfolded) result.lines.forEach((a, j) => places.push([i, j]));
        });
        if (places.length === 0) return;
        const now = places.findIndex(p => p[0] === selected && p[1] === action);
        const next = places[Math.max(0, Math.min(places.length - 1, now + step))];
        keyed = true;
        select(next[0], next[1]);
        keyed = false;
    }
    property bool keyed: false   // while the keyboard moves it: the scroll that follows takes about 50 ms (QuickSpring)
    function select(row, which) {
        selected = row;
        action = which;
    }

    // Opening what is selected

    // An app opens, or goes to its last used window; with Shift, an open one shows its menu.
    function choose(shift, byMouse) {
        const result = current;
        if (!result || result.kind === "none") return;
        if (result.kind === "setting") {
            remember(">" + result.entry.id);
            if (result.toggle && !shift) {   // and it stays open. With Shift, where it is
                const on = !result.toggle.on();
                Cove.toggle(on);
                result.toggle.set(on);
                return;
            }
        }
        Cove.tap();
        if (result.kind === "tool") {
            remember("!" + result.action.id);
            if (!result.action.stays) close();   // the others turn the launcher into what they show
            if (result.action.late) waiting = result.action.run;
            else result.action.run();
            return;
        }
        if (result.kind === "example") { type(result.title); return; }
        const line = action >= 0 ? result.lines?.[action] : null;
        if (shift && result.kind === "app" && !line && canUnfold(result)) {   // its menu
            if (unfolded === selected) fold();
            else unfold(byMouse);
            return;
        }
        if (line?.kind === "pin") {   // and it stays open, with the other line in its place
            Dock.pin(result.entry.id, !Dock.pinned.includes(result.entry.id));
            refreshing = true;
            results = results.map(one => one === result ? appResult(one.entry) : one);
            refreshing = false;
            return;
        }
        if (line?.kind === "window") {
            going = line.window;
        } else if (result.windows > 0 && !line) {
            going = result.lines[0].window;   // the last used
        } else if (result.kind === "app") {
            openApp(result.entry, line?.action ?? null);
        } else if (result.kind === "file") {
            run(["xdg-open", result.path], "");
        } else if (result.kind === "web") {
            browserLookup.createObject(launch, { query: result.text });
        } else if (result.kind === "sum") {
            Quickshell.clipboardText = result.text;
        }
        close();
        if (going) late.restart();
        if (result.kind === "setting") Settings.show(result.entry);
    }
    // What shows or reads the screen starts once the launcher has left it (Launcher).
    property var waiting: null
    onOpenChanged: if (open) waiting = null
    function left() {
        const run = waiting;
        waiting = null;
        run?.();
    }
    // The window to go to, once the field has let go of the keyboard: Hyprland then gives it back to the
    // window that had it, and would undo a focus asked for before.
    property var going: null
    onKeyboardLost: if (!open) go()
    Timer { id: late; interval: 200; onTriggered: launch.go() }
    function go() {
        late.stop();
        const window = going;
        going = null;
        if (window && !open) Dock.go(window);
    }
    Component {
        id: browserLookup

        Process {
            id: lookup
            required property string query
            command: ["xdg-settings", "get", "default-web-browser"]
            running: true
            stdout: StdioCollector { id: browserId }
            onExited: code => {
                launch.searchWeb(code === 0 ? browserId.text.trim().replace(/\.desktop$/, "") : "", lookup.query);
                lookup.destroy();
            }
        }
    }
    function searchWeb(id, text) {
        const browser = id ? DesktopEntries.byId(id) : null;
        if (browser?.command.length) {
            const name = id.toLowerCase();
            if (/^(zen|app\.zen_browser\.zen|firefox(-esr|-nightly|-developer-edition)?|org\.mozilla\.firefox|librewolf|io\.gitlab\.librewolf-community)$/.test(name)) {
                // Gecko treats a leading dash as an option, even after --search.
                run([...browser.command, "--search", text.startsWith("-") ? " " + text : text], browser.workingDirectory);
                return;
            }
            if (/^(chromium(-browser)?|org\.chromium\.chromium|google-chrome(-stable|-beta|-unstable)?|com\.google\.chrome|brave(-browser|-origin)?|com\.brave\.browser|vivaldi(-stable|-snapshot)?|com\.vivaldi\.vivaldi)$/.test(name)) {
                run([...browser.command, "? " + text], browser.workingDirectory);
                return;
            }
        }
        run(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(text)], "");
    }
    function openApp(entry, action) {
        const command = (action ?? entry).command;
        remember(entry.id);
        run(entry.runInTerminal ? DefaultApps.terminalCommand(command) : command, entry.workingDirectory);
    }
    function run(command, folder) {
        const clean = ["env", "-u", "MALLOC_CONF", "-u", "QS_DISABLE_CRASH_HANDLER", ...command];   // scripts/start's, for sula alone
        Quickshell.execDetached(folder ? { command: clean, workingDirectory: folder } : { command: clean });
    }
    // How much each app is used, and each setting (">" before its id) and action ("!") from here: { id: { count, time } }
    property var used: ({})
    function remember(id) {
        const now = Date.now();
        used = Object.assign({}, used, { [id]: { count: Find.weight(used[id], now) + 1, time: now } });
        saved.setText(JSON.stringify(used) + "\n");
    }
    FileView {
        id: saved
        path: Quickshell.env("HOME") + "/.config/sula/launches"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try { used = JSON.parse(saved.text()); } catch (e) {}   // the first time, there is none
    }
}
