pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.common
import qs.common.options
import qs.services
import "search.js" as Find

// The window switcher (Alt+Tab at first): the windows, most recent first, and the one chosen. It asks
// Hyprland for them only when it opens; letting go of the key held goes to the chosen one. A quick tap goes to the window before with
// nothing drawn and no sound: it shows once the key is held for `Theme.switcherWait`, or at a second Tab.
Singleton {
    id: switcher

    property string screenName: ""
    property bool open: false     // it has the keyboard, drawn or not
    property bool shown: false    // and is drawn
    property var windows: []
    property int selected: 0
    readonly property var current: windows[selected] ?? null
    property int step: 1   // where to move once the list arrives
    property bool stepSound: false
    readonly property bool glass: Options.switcher === "glass"
    readonly property bool shelf: Options.switcher === "shelf"

    function next(delta, audible = false) {
        if (open) {
            const first = !shown;
            shown = true;
            if (windows.length === 0) return;
            const previous = selected;
            selected = (selected + delta + windows.length) % windows.length;
            if (audible && (first || selected !== previous)) Cove.switcherStep();
            return;
        }
        if (clients.running) {   // a second Tab before the list came
            step += delta;
            shown = true;
            return;
        }
        step = delta;
        stepSound = audible;
        shown = false;
        held.restart();
        clients.running = true;
    }
    function close() { open = false; shown = false; held.stop(); }
    Timer { id: held; interval: Theme.switcherWait; onTriggered: { switcher.shown = true; if (switcher.open) switcher.sound(); } }
    function sound() { if (stepSound && selected !== 0) Cove.switcherStep(); }   // of the first step, as it shows

    function focusWindow(address) {
        Hyprland.dispatch(`hl.dsp.focus({ window = "address:${address}" })`);
        Hyprland.dispatch("hl.dsp.window.bring_to_top()");
    }

    function iconOf(window) {
        if (window.class === AppNames.own) return Dock.icon(window.class);
        return Launch.iconOf(Dock.entryOf(window.class)?.icon || window.class);
    }
    // One icon for each app, in the order of its last used window, and its windows together in the list: Tab goes through all of them
    readonly property var apps: {
        const found = [];
        windows.forEach((window, i) => {
            const last = found[found.length - 1];
            if (last && last.class === window.class) last.count++;
            else found.push({ class: window.class, first: i, count: 1, window: window });
        });
        return found;
    }
    readonly property int appIndex: apps.findIndex(a => selected >= a.first && selected < a.first + a.count)
    readonly property var app: apps[appIndex] ?? null
    function nextApp(delta) {   // the arrows up and down, with one row
        if (apps.length === 0) return;
        selected = apps[(appIndex + delta + apps.length) % apps.length].first;
    }
    function nameOf(window) {
        if (window.class === AppNames.own) return AppNames.of(window.class);
        return Dock.entryOf(window.class)?.name || window.class;
    }

    Process {
        id: clients
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = [];
                try { list = JSON.parse(text); } catch (e) {}
                list = list.filter(c => c.mapped && !c.hidden && !c.workspace.name.startsWith("special"))
                    .sort((a, b) => a.focusHistoryID - b.focusHistoryID);
                if (list.length === 0) { switcher.close(); return; }
                const before = list[1] ?? list[0], order = [];
                for (const c of list) if (!order.includes(c.class)) order.push(c.class);
                list = [].concat(...order.map(name => list.filter(c => c.class === name)));
                switcher.windows = list;
                // The one before this, or the last when going back; each Tab more, one further
                const start = switcher.step > 0 ? list.indexOf(before) + switcher.step - 1 : switcher.step;
                switcher.selected = (start % list.length + list.length) % list.length;
                const name = Hyprland.focusedMonitor?.name;
                const screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0];
                if (!screen) { switcher.close(); return; }
                Menus.opened(switcher);
                switcher.screenName = screen.name;
                switcher.open = true;
                if (switcher.shown) switcher.sound();
            }
        }
    }
}
