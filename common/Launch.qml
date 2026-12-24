pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "calc.js" as Calc
import "units.js" as Units
import "search.js" as Find

// The launcher: where it is open, what it found and what is selected. It searches the apps;
// ">" first searches the settings, "/" files, "?" the web and ":" the emoji (Emoji), and a sum or a measure ("10 km") shows its result. The clipboard history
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

    property string query: ""
    property var results: []
    property int selected: 0
    property int unfolded: -1   // the result whose lines show: the windows of an open app, and its actions
    property int action: -1     // the line selected, or the app itself
    readonly property var current: results[selected] ?? null
    // The rest of the name, when the text is the start of it.
    readonly property string completion: query !== "" && current?.kind === "app"
        && current.title.toLowerCase().startsWith(query.toLowerCase()) ? current.title.slice(query.length) : ""

    function toggle() {
        if (open && mode === "apps") { close(); return; }
        query = "";
        update();
        show("apps");
    }
    function show(what) {   // opens it, or turns one into the other
        pause.stop();
        finder.running = false;
        mode = what;
        if (open) { Cove.tap(); return; }
        const name = Hyprland.focusedMonitor?.name;
        const screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0];
        if (!screen) return;
        Cove.toggle(true);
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
    function update() {
        pause.stop();
        const rest = query.slice(1).trim();
        if (query.startsWith(">")) {
            settings.wanted = true;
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
        const list = (query.trim() ? Find.find([...apps, ...unlisted()], query, used, Date.now(), titles) : suggested()).map(appResult);
        const sum = Calc.calculate(query);
        if (sum !== null) {
            const text = String(sum).replace(".", query.includes(",") ? "," : ".");
            return [{ kind: "sum", title: text, detail: "Copy", glyph: Icons.calculate, text: text }, ...list];
        }
        const measures = Units.looksLike(query) ? Units.find(query, units()) : null;
        if (measures) return [...measures.map(m => ({ kind: "sum", title: m.text, detail: m.asked ? "Copy" : m.name, glyph: Icons.calculate, text: m.text })), ...list];
        if (list.length === 0 && query.trim())
            return [{ kind: "none", title: "No apps", detail: prefixes.map(p => p.key + " " + p.name.toLowerCase()).join("    "), glyph: Icons.search }];
        return list;
    }

    // The settings, as their own search finds them. Made with the first ">", and gone when the launcher closes.
    LazyLoader {
        id: settings
        property bool wanted: false
        active: wanted
        source: Qt.resolvedUrl("../bar/SettingsIndex.qml")
        onItemChanged: if (item) { item.searching = true; launch.refresh(); }
    }
    readonly property var found: (settings.item?.findable ?? []).map(Find.prepare)
    readonly property string foundIds: found.map(f => f.entry.id).join("\n")
    onFoundIdsChanged: refresh()   // the system answers little by little what it has
    // The same search again, with what was selected still selected and nothing scrolled.
    property bool refreshing: false
    function refresh() {
        if (!open || !query.startsWith(">")) return;
        const id = current?.entry?.id;
        refreshing = true;
        const now = findSettings(query.slice(1).trim());
        const at = now.findIndex(result => result.entry?.id === id);
        unfolded = -1;
        action = -1;
        results = now;
        selected = Math.max(0, at);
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
        if (entries.length === 0) return settings.item ? [{ kind: "none", title: "No settings", glyph: Icons.search }] : [];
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
                launch.list(found.length + own.length === 0 ? [{ kind: "none", title: "No files", glyph: Icons.search }] : [...own, ...found.map(f => ({
                    kind: "file", title: f.name, path: f.path, glyph: f.path.endsWith("/") ? Icons.folder : Icons.file,
                    detail: f.path.replace(/\/[^/]*\/?$/, "").replace(home, "~")
                }))]);
            }
        }
    }

    // Choosing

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
    property bool keyed: false   // while the keyboard moves it: what follows the selection is there in about 50 ms (QuickSpring)
    function select(row, which) {
        selected = row;
        action = which;
    }

    // Opening what is selected

    // An open app shows its menu; with Shift, or closed, it opens.
    function choose(shift, byMouse) {
        const result = current;
        if (!result || result.kind === "none") return;
        if (result.kind === "setting") {
            remember(">" + result.entry.id);
            if (result.toggle) {   // and it stays open
                const on = !result.toggle.on();
                Cove.toggle(on);
                result.toggle.set(on);
                return;
            }
        }
        Cove.tap();
        const line = action >= 0 ? result.lines?.[action] : null;
        if (shift && result.kind === "app" && !line && canUnfold(result)) {   // its menu
            if (unfolded === selected) fold();
            else unfold(byMouse);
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
        const clean = ["env", "-u", "MALLOC_CONF", ...command];   // scripts/start's, for sula alone
        Quickshell.execDetached(folder ? { command: clean, workingDirectory: folder } : { command: clean });
    }
    // How much each app is used, and each setting from here (">" before its id): { id: { count, time } }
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
