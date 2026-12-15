pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The window switcher (Super+Tab): the windows, most recent first, and the one chosen. It asks
// Hyprland for them only when it opens; letting go of Super goes to the chosen one.
Singleton {
    id: switcher

    property string screenName: ""   // "" = closed
    readonly property bool open: screenName !== ""
    property var windows: []
    property int selected: 0
    readonly property var current: windows[selected] ?? null
    property int step: 1   // where to move once the list arrives
    // What is behind the icons: "none", only the icons with the dock's shadow, the chosen one grown
    // as in the dock; or "glass", a dark glass with a highlight that slides. Chosen in the settings.
    readonly property string background: Options.switcher
    readonly property bool bare: background === "none"

    function next(delta) {
        if (open) {
            if (windows.length > 0) selected = (selected + delta + windows.length) % windows.length;
            return;
        }
        step = delta;
        if (!clients.running) clients.running = true;
    }
    function close() { screenName = ""; }

    function choose() {
        const window = current;
        close();   // Hyprland ignores a change of focus while the switcher has the keyboard
        if (!window) return;
        Qt.callLater(() => {
            Hyprland.dispatch(`hl.dsp.focus({ window = "address:${window.address}" })`);
            Hyprland.dispatch("hl.dsp.window.bring_to_top()");
        });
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
            }
        }
    }
}
