pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "calc.js" as Calc
import "search.js" as Find

// The launcher: where it is open, what it found and what is selected. It searches the apps;
// "/" first searches files and "?" the web, and a sum shows its result.
Singleton {
    id: launch

    property string screenName: ""   // "" = closed
    readonly property bool open: screenName !== ""

    property string query: ""
    property var results: []
    property int selected: 0
    property int unfolded: -1   // the result whose actions show
    property int action: -1     // the one selected, or the app itself
    readonly property var current: results[selected] ?? null
    // The rest of the name, when the text is the start of it.
    readonly property string completion: query !== "" && current?.kind === "app"
        && current.title.toLowerCase().startsWith(query.toLowerCase()) ? current.title.slice(query.length) : ""

    function toggle() {
        if (open) { close(); return; }
        const name = Hyprland.focusedMonitor?.name;
        const screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0];
        if (!screen) return;
        query = "";
        update();
        Menus.opened(launch);
        screenName = screen.name;
    }
    function close() {
        screenName = "";
        pause.stop();
        finder.running = false;
    }
    Connections {   // the screen was unplugged
        target: Quickshell
        function onScreensChanged() { if (!Quickshell.screens.some(s => s.name === launch.screenName)) launch.close(); }
    }

    // Searching

    readonly property var apps: DesktopEntries.applications.values.map(Find.prepare)
    onAppsChanged: if (open && !/^[\/?]/.test(query)) update()   // installed or removed meanwhile
    function type(text) {
        if (text === query) return;
        query = text;
        update();
    }
    function update() {
        pause.stop();
        const rest = query.slice(1).trim();
        if (query.startsWith("/")) {
            if (rest.length > 1) pause.restart();   // what was there stays until the files come
            else show([]);
        } else if (query.startsWith("?")) {
            show(rest ? [{ kind: "web", title: "Search the web", detail: rest, glyph: Icons.globe, text: rest }] : []);
        } else {
            show(findApps());
        }
    }
    function show(list) {
        unfolded = -1;
        action = -1;
        selected = 0;
        results = list;
    }
    function findApps() {
        const list = Find.find(apps, query, used, Date.now()).slice(0, query.trim() ? Theme.launcherRows : 6).map(entry => ({
            kind: "app", title: entry.name, entry: entry, actions: entry.actions, glyph: Icons.apps,
            icon: entry.icon ? Quickshell.iconPath(entry.icon, true) : ""
        }));
        const sum = Calc.calculate(query);
        if (sum !== null) {
            const text = String(sum).replace(".", query.includes(",") ? "," : ".");
            return [{ kind: "sum", title: text, detail: "Copy", glyph: Icons.calculate, text: text }, ...list].slice(0, Theme.launcherRows);
        }
        if (list.length === 0 && query.trim())
            return [{ kind: "none", title: "No apps", detail: "?  web    /  files", glyph: Icons.search }];
        return list;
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
                const found = Find.sortFiles(text.split("\n").filter(p => p), finder.text).slice(0, Theme.launcherRows);
                launch.show(found.length === 0 ? [{ kind: "none", title: "No files", glyph: Icons.search }] : found.map(f => ({
                    kind: "file", title: f.name, path: f.path, glyph: f.path.endsWith("/") ? Icons.folder : Icons.file,
                    detail: f.path.replace(/\/[^/]*\/?$/, "").replace(home, "~")
                })));
            }
        }
    }

    // Choosing

    function canUnfold(result) { return (result?.actions?.length ?? 0) > 0; }
    function unfold() {
        if (!canUnfold(current)) return;
        unfolded = selected;
        action = 0;
    }
    function fold() {
        unfolded = -1;
        action = -1;
    }
    function move(step) {
        const places = [];
        results.forEach((result, i) => {
            places.push([i, -1]);
            if (i === unfolded) result.actions.forEach((a, j) => places.push([i, j]));
        });
        if (places.length === 0) return;
        const now = places.findIndex(p => p[0] === selected && p[1] === action);
        const next = places[Math.max(0, Math.min(places.length - 1, now + step))];
        select(next[0], next[1]);
    }
    function select(row, which) {
        selected = row;
        action = which;
    }

    // Opening what is selected

    function choose() {
        const result = current;
        if (!result || result.kind === "none") return;
        if (result.kind === "app") {
            const chosen = action >= 0 ? result.actions[action] : result.entry;
            remember(result.entry.id);
            run(result.entry.runInTerminal ? inTerminal(chosen.command) : chosen.command, result.entry.workingDirectory);
        } else if (result.kind === "file") {
            run(["xdg-open", result.path], "");
        } else if (result.kind === "web") {
            run(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(result.text)], "");
        } else if (result.kind === "sum") {
            Quickshell.clipboardText = result.text;
        }
        close();
    }
    function run(command, folder) {
        Quickshell.execDetached(folder ? { command: command, workingDirectory: folder } : { command: command });
    }
    function inTerminal(command) {
        return ["sh", "-c", `
            command -v xdg-terminal-exec >/dev/null && exec xdg-terminal-exec "$@"
            for terminal in "$TERMINAL" kitty foot alacritty ghostty konsole xterm; do
                [ -n "$terminal" ] && command -v "$terminal" >/dev/null && exec "$terminal" -e "$@"
            done
        `, "sh", ...command];
    }

    // How much each app is used: { id: { count, time } }
    property var used: ({})
    function remember(id) {
        const now = Date.now();
        used = Object.assign({}, used, { [id]: { count: Find.weight(used[id], now) + 1, time: now } });
        saved.setText(JSON.stringify(used) + "\n");
    }
    FileView {
        id: saved
        path: Quickshell.env("HOME") + "/.config/kyma/launches"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try { used = JSON.parse(saved.text()); } catch (e) {}   // the first time, there is none
    }
}
