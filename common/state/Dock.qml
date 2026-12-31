pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import qs.common
import qs.common.options
import qs.services

// The apps of the dock: the pinned ones, in their order, then the others that are open. The same
// on every screen. An app is known by its key: the id of its desktop entry or, without one, the
// appId of its windows.
Singleton {
    id: dock

    property var pinned: []   // keys, as saved
    readonly property var entries: {
        const found = {};
        for (const entry of DesktopEntries.applications.values) found[entry.id] = entry;
        return found;
    }
    readonly property var running: {   // { key: { entry, windows } }, in the order they opened
        const found = {}, installed = entries;   // looked up again when an app is installed
        for (const window of ToplevelManager.toplevels.values) {
            if (!window.appId) continue;
            const entry = entryOf(window.appId);
            const key = entry?.id ?? window.appId;
            if (!found[key]) found[key] = { entry: entry, windows: [] };
            found[key].windows.push(window);
        }
        return found;
    }
    // Not an app: it opens the launcher. Saved with the pinned ones, but always first, in a section of its own; a new
    // installation has it
    readonly property string finder: "sula:search"
    readonly property bool finding: pinned.includes(finder)
    readonly property var fixed: pinned.filter(key => key !== finder && (entries[key] || running[key]))   // not the uninstalled ones
    readonly property var keys: [...(finding ? [finder] : []), ...fixed, ...Object.keys(running).filter(key => !fixed.includes(key))]

    function entryOf(appId) { return AppNames.entryOf(appId); }
    function entry(key) { return running[key]?.entry ?? entries[key] ?? null; }
    function windows(key) { return running[key]?.windows ?? []; }
    function name(key) { return key === finder ? "Search" : AppNames.of(key); }
    function icon(key) {
        if (key === finder) return Qt.resolvedUrl("../search.svg");
        if (key === AppNames.own) return Qt.resolvedUrl("../settings.svg");
        return Launch.iconOf(entry(key)?.icon || key);
    }

    // Windows that asked for attention and were not seen since, by address. Counted here: Quickshell's own `urgent` misses some
    // (one in the workspace in sight). A new window asks as it opens, just before it gets the focus: only what still asks counts.
    property var calling: []
    property var asking: []
    function calls(key) { return calling.length > 0 && Hyprland.toplevels.values.some(w => calling.includes(w.address) && !w.activated && windows(key).includes(w.wayland)); }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "urgent") { dock.asking = dock.asking.concat([event.data]); heard.restart(); }
            else if (event.name === "activewindowv2" || event.name === "closewindow") {
                if (dock.asking.includes(event.data)) dock.asking = dock.asking.filter(w => w !== event.data);
                if (dock.calling.includes(event.data)) dock.calling = dock.calling.filter(w => w !== event.data);
            }
        }
    }
    Timer { id: heard; interval: 100; onTriggered: { dock.calling = dock.calling.concat(dock.asking); dock.asking = []; } }

    // The screen it is on: the one with the pointer, which Hyprland gives the focus. The dock there goes out by its edge and
    // is unloaded, and another comes in on the new one. With room made for it, on every screen: windows would change size each time.
    property var screens: []   // the names of those that may have it
    readonly property bool everywhere: Options.dockAlwaysOpen && Options.dockMakeRoom
    property string home: ""
    property var homes: []     // with a dock loaded: `home`, and those where it is still going out
    property string held: ""   // where its menu is open or an app is in the hand: it stays until then
    property bool moved: false // since the start: the first is simply there
    readonly property string focused: Hyprland.focusedMonitor?.name ?? ""
    onScreensChanged: follow()
    onEverywhereChanged: follow()
    onHeldChanged: if (held === "") passing.restart()
    onFocusedChanged: home === "" ? follow() : passing.restart()
    Timer { id: passing; interval: 100; onTriggered: dock.follow() }   // not on a screen only crossed on the way to another
    function isHome(name) { return everywhere || name === home; }
    function follow() {
        if (!screens.includes(held)) {
            const to = screens.includes(focused) ? focused : screens.includes(home) ? home : screens[0] ?? "";
            if (home !== "" && to !== home) moved = true;
            home = to;
        }
        const now = screens.filter(name => isHome(name) || homes.includes(name));
        if (now.join("\n") !== homes.join("\n")) homes = now;
    }
    function gone(name) { if (!isHome(name)) homes = homes.filter(one => one !== name); }

    // Opening and going to windows

    property var recent: []   // the windows, the last used first
    function remember() {
        const now = ToplevelManager.activeToplevel;
        if (now) recent = [now, ...recent.filter(w => w !== now && ToplevelManager.toplevels.values.includes(w))];
    }
    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() { dock.remember(); }
    }

    function launch(key) {
        if (!entry(key)) return;
        starting = Object.assign({}, starting, { [key]: { windows: windows(key).length, since: Date.now() } });
        settle();
        Launch.openApp(entry(key), null);
    }

    // The apps opening: until one more window of theirs shows up, or for Theme.dockStarting.
    property var starting: ({})   // { key: { windows, since } }
    function isStarting(key) { return starting[key] !== undefined; }
    function settle() {
        const now = Date.now(), left = {};
        for (const key in starting)
            if (windows(key).length <= starting[key].windows && now - starting[key].since < Theme.dockStarting) left[key] = starting[key];
        if (Object.keys(left).length !== Object.keys(starting).length) starting = left;
        const ends = Object.keys(left).map(key => left[key].since + Theme.dockStarting - now);
        if (ends.length > 0) { startLimit.interval = Math.max(50, Math.min(...ends)); startLimit.restart(); }
        else startLimit.stop();
    }
    onRunningChanged: if (Object.keys(starting).length > 0) settle()
    Timer { id: startLimit; onTriggered: dock.settle() }
    function press(key) { windows(key).length > 0 ? cycle(key, 1) : launch(key); }
    // To the window used last or, when already in one, to the next.
    function cycle(key, step) {
        const own = windows(key);
        if (own.length === 0) return;
        const at = own.findIndex(w => w.activated);
        if (at >= 0 && own.length === 1) return;
        go(at >= 0 ? own[(at + step + own.length) % own.length] : recent.find(w => own.includes(w)) ?? own[0]);
    }
    // Through Hyprland: with its focus_on_activate off, activate() does nothing.
    function go(window) {
        const address = Hyprland.toplevels.values.find(w => w.wayland === window)?.address;
        if (!address) window.activate();
        else Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ window = "address:0x${address}" })` : `focuswindow address:0x${address}`);
    }
    function close(key) { windows(key).forEach(w => w.close()); }

    // The apps with a tray icon go on running without windows: the menu offers to quit them.
    property var trayApps: []   // as scripts/tray-apps tells them
    readonly property var trayed: {   // { key: [pid] }
        const found = {};
        for (const app of trayApps) {
            const key = keyOfTray(app);
            if (key) found[key] = [...(found[key] ?? []), app.pid];
        }
        return found;
    }
    function keyOfTray(app) {
        const program = AppNames.program(app.program).toLowerCase();
        const generic = /^(electron\d*|python[\d.]*|java|node|xdg-dbus-proxy)$/.test(program);   // runs others: the name tells
        const name = generic ? undefined : Object.keys(AppNames.byProgram).find(p => p.toLowerCase() === program);
        const entry = app.flatpak ? AppNames.entryOf(app.flatpak)
            : (generic ? null : DesktopEntries.heuristicLookup(program)) ?? AppNames.byProgram[name]   // several may run the same one
            ?? app.names.map(n => DesktopEntries.heuristicLookup(n)).find(e => e);
        return entry?.id ?? null;
    }
    function quit(key) { (trayed[key] ?? []).forEach(pid => Quickshell.execDetached([Quickshell.shellDir + "/scripts/tray-apps", "quit", String(pid)])); }
    Process {
        id: trayReader
        readonly property bool wanted: Options.dockEnabled   // only its menus use it
        onWantedChanged: running = wanted
        Component.onCompleted: running = wanted
        command: [Quickshell.shellDir + "/scripts/tray-apps"]
        stdout: StdioCollector { onStreamFinished: dock.trayApps = JSON.parse(text || "[]") }
    }
    Timer {
        id: trayChange
        interval: 300   // time for the icon to have a name
        onTriggered: {
            if (!trayReader.wanted) return;
            if (trayReader.running) restart();
            else trayReader.running = true;
        }
    }
    Connections {
        target: SystemTray.items
        function onValuesChanged() { trayChange.restart(); }
    }

    // What the menu of an app offers
    function commands(key) {
        if (key === AppNames.own) return ["Close"];   // not an app to start or to pin
        if (key === finder) return ["Remove"];
        const own = windows(key);
        const actions = (entry(key)?.actions ?? []).map(a => a.name);
        const sections = [
            own.length > 0 && actions.length === 0 && entry(key) ? ["New window"] : actions,
            pinned.includes(key) ? ["Unpin"] : entry(key) ? ["Pin"] : [],
            [...(own.length > 1 ? ["Close all"] : own.length > 0 ? ["Close"] : []), ...(trayed[key] ? ["Quit"] : [])]
        ];
        return sections.filter(list => list.length > 0).reduce((all, list) => all.length > 0 ? [...all, "", ...list] : list, []);
    }
    function run(key, command) {
        const action = entry(key)?.actions?.find(a => a.name === command);
        if (action) Launch.openApp(entry(key), action);
        else if (command === "New window") launch(key);
        else if (command === "Remove") pin(key, false);
        else if (command === "Pin" || command === "Unpin") pin(key, command === "Pin");
        else if (command === "Quit") quit(key);
        else close(key);
    }

    function pin(key, on, first) {
        const others = pinned.filter(k => k !== key);
        pinned = !on ? others : first ? [key, ...others] : [...others, key];
        save();
    }

    // Puts an app among the pinned ones. Saved apart, when it is let go; `undo` if the drag was cut short.
    property var before: null   // the order there was
    function undo() { if (before) pinned = before; before = null; }
    function place(key, index) {
        const others = fixed.filter(k => k !== key);
        const missing = pinned.filter(k => k !== key && !others.includes(k));
        const next = [...others.slice(0, index), key, ...others.slice(index), ...missing];
        if (next.join("\n") === pinned.join("\n")) return;
        before = before ?? pinned;
        pinned = next;
    }
    function save() { before = null; saved.setText(pinned.map(key => key + "\n").join("")); }
    FileView {
        id: saved
        path: Quickshell.env("HOME") + "/.config/sula/dock"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        if (FirstUse.fresh) { pin(finder, true); }
        else pinned = saved.text().split("\n").map(line => line.trim()).filter((key, i, all) => key && all.indexOf(key) === i);
        remember();
        Hyprland.refreshToplevels();
    }

    // Whether a window is over a part of a screen. Hyprland does not tell when one that
    // floats is dragged: that shows with the next event.
    property var specials: ({})   // the special workspace showing on each screen
    function over(screen, part) {   // whether there is a window in that part of the screen
        return windowsOn(screen).some(w => w.y + w.height > part.y && w.y < part.y + part.height
            && w.x < part.x + part.width && w.x + w.width > part.x);
    }
    function hidden(screen, part) {   // whether windows cover all of that part: what is left as each one is cut out of it
        let left = [part];
        for (const w of windowsOn(screen)) {
            const rest = [];
            for (const p of left) {
                const x1 = Math.max(p.x, w.x), x2 = Math.min(p.x + p.width, w.x + w.width);
                const y1 = Math.max(p.y, w.y), y2 = Math.min(p.y + p.height, w.y + w.height);
                if (x1 >= x2 || y1 >= y2) { rest.push(p); continue; }
                rest.push(Qt.rect(p.x, p.y, p.width, y1 - p.y), Qt.rect(p.x, y2, p.width, p.y + p.height - y2),
                          Qt.rect(p.x, y1, x1 - p.x, y2 - y1), Qt.rect(x2, y1, p.x + p.width - x2, y2 - y1));
            }
            left = rest.filter(p => p.width > 0 && p.height > 0);
        }
        return left.length === 0;
    }
    function windowsOn(screen) {   // where the windows in sight are, from the corner of the screen
        const monitor = Hyprland.monitorFor(screen);
        const special = specials[screen.name] ?? monitor?.lastIpcObject?.specialWorkspace?.name ?? "";
        return Hyprland.toplevels.values.filter(window => {
            const shows = window.workspace && (window.workspace === monitor?.activeWorkspace || (special && window.workspace.name === special));
            const about = window.lastIpcObject;
            return shows && about?.at && about.size && !about.hidden;
        }).map(window => {
            const { at, size } = window.lastIpcObject;
            return Qt.rect(at[0] - screen.x, at[1] - screen.y, size[0], size[1]);
        });
    }
    function look() { again.restart(); }
    Timer { id: again; interval: 60; onTriggered: Hyprland.refreshToplevels() }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activespecial") {
                const [workspace, screen] = event.data.split(",");
                dock.specials = Object.assign({}, dock.specials, { [screen]: workspace });
            }
            if (/^(openwindow|closewindow|movewindow|changefloatingmode|fullscreen|workspace|activespecial|activewindow)$/.test(event.name))
                dock.look();
        }
    }

    readonly property real plate: Math.max(0, Math.min(1, cover.value))
    readonly property real shelf: Math.max(0, Math.min(1, ledge.value))
    Spring { id: cover; target: Options.dock === "glass" ? 1 : 0 }
    Spring { id: ledge; target: Options.dock === "shelf" ? 1 : 0 }
}
