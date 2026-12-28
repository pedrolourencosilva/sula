pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.common.options

// The numbers of the workspaces a display has, open or not, for "Empty workspaces": those the rules of Hyprland give it, or
// 1 to 10 without rules. Asked once, and again when its config changes, only with that option on.
Singleton {
    id: slots
    readonly property bool wanted: ModuleOptions.emptyWorkspaces
    property bool known: false
    property var rules: []   // { id, monitor }, as written there: a name or "desc:" and how the description starts

    onWantedChanged: ask()
    Component.onCompleted: ask()
    function ask() { if (wanted) query.running = true; }
    Connections {
        target: slots.wanted ? Hyprland : null
        function onRawEvent(event) { if (event.name === "configreloaded") slots.ask(); }
    }
    Process {
        id: query
        command: ["hyprctl", "workspacerules", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    slots.rules = JSON.parse(text).filter(rule => rule.enabled !== false && rule.monitor && /^[1-9]\d*$/.test(rule.workspaceString))
                        .map(rule => ({ id: Number(rule.workspaceString), monitor: rule.monitor }));
                } catch (error) { slots.rules = []; }
                slots.known = true;
            }
        }
    }

    function fits(rule, monitor) {
        return rule.monitor.startsWith("desc:") ? (monitor.description ?? "").startsWith(rule.monitor.slice(5).trim()) : rule.monitor === monitor.name;
    }
    function of(monitor) {   // null: of all the displays
        if (!known) return [];   // or others would show first, for an instant
        const connected = Hyprland.monitors.values;
        const ruled = rules.filter(rule => connected.some(one => fits(rule, one)));
        const own = (monitor ? ruled.filter(rule => fits(rule, monitor)) : ruled).map(rule => rule.id);
        if (own.length > 0) return own;
        return Array.from({ length: 10 }, (_, i) => i + 1).filter(id => !ruled.some(rule => rule.id === id));   // the others belong to another
    }
}
