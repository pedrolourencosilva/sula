pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The window switcher (Super+Tab): the windows, most recent first, and the one chosen. It asks
// Hyprland for them only when it opens; letting go of Super goes to the chosen one.
Singleton {
    id: switcher

    property string screenName: ""
    property bool open: false
    property var windows: []
    property int selected: 0
    readonly property var current: windows[selected] ?? null
    property bool keyed: false   // while the keyboard moves it (see Launch)
    property int step: 1   // where to move once the list arrives
    property bool stepSound: false
    readonly property bool glass: Options.switcher === "glass"
    readonly property bool shelf: Options.switcher === "shelf"

    function next(delta, audible = false) {
        if (open) {
            if (windows.length === 0) return;
            const previous = selected;
            keyed = true;
            selected = (selected + delta + windows.length) % windows.length;
            keyed = false;
            if (audible && selected !== previous) Cove.switcherStep();
            return;
        }
        step = delta;
        stepSound = audible;
        if (!clients.running) clients.running = true;
    }
    function close() { open = false; }

    function focusWindow(address) {
        Hyprland.dispatch(`hl.dsp.focus({ window = "address:${address}" })`);
        Hyprland.dispatch("hl.dsp.window.bring_to_top()");
    }

    function iconOf(window) {
        if (window.class === AppNames.own) return Dock.icon(window.class);
        return Launch.iconOf(Dock.entryOf(window.class)?.icon || window.class);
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
                list = list.filter(c => c.mapped && !c.hidden && c.workspace.id > 0)
                    .sort((a, b) => a.focusHistoryID - b.focusHistoryID);
                if (list.length === 0) return;
                switcher.windows = list;
                // The one before this, or the last when going back
                switcher.selected = list.length > 1 ? (switcher.step > 0 ? 1 : list.length - 1) : 0;
                const name = Hyprland.focusedMonitor?.name;
                const screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0];
                if (!screen) return;
                Menus.opened(switcher);
                switcher.screenName = screen.name;
                switcher.open = true;
                if (switcher.stepSound && switcher.selected !== 0) Cove.switcherStep();
            }
        }
    }
}
