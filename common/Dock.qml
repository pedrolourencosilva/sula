pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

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
    readonly property var fixed: pinned.filter(key => entries[key] || running[key])   // not the uninstalled ones
    readonly property var keys: [...fixed, ...Object.keys(running).filter(key => !fixed.includes(key))]

    // "ski-trash" also belongs to "ski".
    function entryOf(appId) {
        const entry = DesktopEntries.heuristicLookup(appId);
        if (entry) return entry;
        const parts = appId.split("-");
        while (parts.pop() && parts.length > 0) {
            const shorter = DesktopEntries.byId(parts.join("-"));
            if (shorter) return shorter;
        }
        return null;
    }
    function entry(key) { return running[key]?.entry ?? entries[key] ?? null; }
    function windows(key) { return running[key]?.windows ?? []; }
    function name(key) { return entry(key)?.name || key; }
    function icon(key) { return Launch.iconOf(entry(key)?.icon || key); }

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

    // What the menu of an app offers
    function commands(key) {
        const own = windows(key);
        const actions = (entry(key)?.actions ?? []).map(a => a.name);
        const sections = [
            own.length > 0 && actions.length === 0 && entry(key) ? ["New window"] : actions,
            pinned.includes(key) ? ["Unpin"] : entry(key) ? ["Pin"] : [],
            own.length > 1 ? ["Close all"] : own.length > 0 ? ["Close"] : []
        ];
        return sections.filter(list => list.length > 0).reduce((all, list) => all.length > 0 ? [...all, "", ...list] : list, []);
    }
    function run(key, command) {
        const action = entry(key)?.actions?.find(a => a.name === command);
        if (action) Launch.openApp(entry(key), action);
        else if (command === "New window") launch(key);
        else if (command === "Pin") { pinned = [...pinned, key]; save(); }
        else if (command === "Unpin") { pinned = pinned.filter(k => k !== key); save(); }
        else close(key);
    }

    // Puts an app among the pinned ones. Saved apart, when it is let go.
    function place(key, index) {
        const others = fixed.filter(k => k !== key);
        const missing = pinned.filter(k => k !== key && !others.includes(k));
        const next = [...others.slice(0, index), key, ...others.slice(index), ...missing];
        if (next.join("\n") !== pinned.join("\n")) pinned = next;
    }
    function save() { saved.setText(pinned.map(key => key + "\n").join("")); }
    FileView {
        id: saved
        path: Quickshell.env("HOME") + "/.config/kyma/dock"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        pinned = saved.text().split("\n").map(line => line.trim()).filter((key, i, all) => key && all.indexOf(key) === i);
        remember();
        Hyprland.refreshToplevels();
        if (wallpaper !== "" && background !== "none") sample.running = true;
    }

    // Whether a window is over the bottom of a screen. Hyprland does not tell when one that
    // floats is dragged: that shows with the next event.
    property var specials: ({})   // the special workspace showing on each screen
    function covered(screen, width, height) {
        const monitor = Hyprland.monitorFor(screen);
        const special = specials[screen.name] ?? monitor?.lastIpcObject?.specialWorkspace?.name ?? "";
        return Hyprland.toplevels.values.some(window => {
            const shows = window.workspace && (window.workspace === monitor?.activeWorkspace || (special && window.workspace.name === special));
            const at = window.lastIpcObject?.at, size = window.lastIpcObject?.size;
            if (!shows || !at || !size || window.lastIpcObject.hidden) return false;
            return at[1] + size[1] > screen.y + screen.height - height
                && at[0] < screen.x + (screen.width + width) / 2 && at[0] + size[0] > screen.x + (screen.width - width) / 2;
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

    // What is behind the icons: "wallpaper", a glass in the colour of the wallpaper, or "none".
    // For now chosen here; later, in the settings.
    property string background: "none"

    // The tone of its glass: the colour of the bottom of the wallpaper, made dark, so that it always
    // belongs to it. Read once per wallpaper, from a small decode of the image; without ImageMagick,
    // a grey. Every screen shows the same image, so one colour serves them all.
    readonly property color glass: Qt.rgba(from.r + (to.r - from.r) * blend.value, from.g + (to.g - from.g) * blend.value,
        from.b + (to.b - from.b) * blend.value, from.a + (to.a - from.a) * blend.value)
    property color from: Theme.dockGlass
    property color to: Theme.dockGlass
    Spring { id: blend }
    property bool tinted: false
    function tint(color) {
        if (!tinted) {   // the first one, as kyma starts, shows at once
            from = to = color;
            tinted = true;
            return;
        }
        const shown = glass, speed = blend.velocity;
        from = shown;
        to = color;
        blend.target = 0;
        blend.snap();
        blend.target = 1;
        blend.velocity = speed;   // carries on from a change still under way
    }
    Process {
        id: sample
        command: ["sh", "-c", `
            command -v magick >/dev/null || exit 0
            exec nice -n 15 magick -define jpeg:size=480x270 "$1" -resize 480x270^ -gravity south -crop 50%x15%+0+0 +repage \\
                -resize '1x1!' -format '%[fx:r] %[fx:g] %[fx:b]' info:
        `, "sh", WallpaperFile.path]
        stdout: StdioCollector {
            onStreamFinished: {
                const [r, g, b] = text.trim().split(" ").map(Number);
                if ([r, g, b].some(isNaN)) return;
                const found = Qt.rgba(r, g, b, 1);
                dock.tint(Qt.hsla(found.hslHue < 0 ? 0 : found.hslHue, Math.min(1, found.hslSaturation * Theme.dockTintSaturation + 0.1),
                    Theme.dockTintLightness, Theme.dockTintAlpha));
            }
        }
    }
    readonly property string wallpaper: WallpaperFile.path
    onBackgroundChanged: if (background !== "none") sample.running = true
    onWallpaperChanged: if (wallpaper !== "" && background !== "none") sample.running = true
}
