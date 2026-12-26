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
    // The windows of an app with more than one here are told apart by their titles
    readonly property var repeated: {
        const count = {};
        for (const window of windows) count[window.class] = (count[window.class] ?? 0) + 1;
        return count;
    }
    readonly property bool titled: Object.values(repeated).some(n => n > 1)
    function titleOf(window) { return repeated[window.class] > 1 ? Find.shortTitle(window.title, nameOf(window)) : ""; }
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
                list = list.filter(c => c.mapped && !c.hidden && c.workspace.id > 0)
                    .sort((a, b) => a.focusHistoryID - b.focusHistoryID);
                if (list.length === 0) { switcher.close(); return; }
                switcher.windows = list;
                // The one before this, or the last when going back
                switcher.selected = (switcher.step % list.length + list.length) % list.length;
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
