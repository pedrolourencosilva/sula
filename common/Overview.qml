pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: overview

    property bool open: false
    property bool ready: false
    property string keyboardScreen: ""
    property var rules: []
    property var clients: []
    property var targets: []
    property var dragged: null
    property point pointer
    property var destination: null
    property bool refreshPending: false

    function toggle() {
        if (open) {
            close();
            return;
        }
        keyboardScreen = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
        if (!keyboardScreen) return;
        Menus.opened(overview);
        ready = false;
        open = true;
        ruleQuery.running = true;
        refresh();
    }

    function close() {
        open = false;
        cancelDrag();
    }

    function refresh() {
        if (!open) return;
        if (clientQuery.running || dragged) refreshPending = true;
        else clientQuery.running = true;
    }

    function parseList(output) {
        try {
            const result = JSON.parse(output);
            return Array.isArray(result) ? result : [];
        } catch (error) {
            return [];
        }
    }

    function ruleIds(monitor) {
        const description = monitor.lastIpcObject?.description ?? "";
        return [...new Set(rules.filter(rule => rule.monitor === monitor.name
                                      || (rule.monitor?.startsWith("desc:")
                                          && description.startsWith(rule.monitor.slice(5))))
                                .map(rule => Number(rule.workspaceString)))].sort((a, b) => a - b);
    }

    // Equal, consecutive blocks starting at 1 are local slots. Interleaved bindings
    // and ad hoc workspace rules keep their Hyprland numbers.
    function localBlockSize() {
        const groups = {};
        for (const rule of rules) {
            if (!rule.monitor) continue;
            const ids = groups[rule.monitor] ?? new Set();
            ids.add(Number(rule.workspaceString));
            groups[rule.monitor] = ids;
        }
        const blocks = Object.values(groups).map(ids => [...ids].sort((a, b) => a - b))
                                           .sort((a, b) => a[0] - b[0]);
        const size = blocks[0]?.length ?? 0;
        if (size < 2 || blocks.length < 2) return 0;
        return blocks.every((block, index) => block.length === size
                    && block.every((id, offset) => id === index * size + offset + 1)) ? size : 0;
    }

    function workspacesFor(monitor) {
        if (!monitor) return [];
        const live = Hyprland.workspaces.values.filter(workspace => workspace.id > 0);
        const here = live.filter(workspace => workspace.monitor === monitor);
        const ids = new Set(here.map(workspace => workspace.id));
        const bound = ruleIds(monitor);
        const local = localBlockSize();
        for (const id of bound) {
            if (!live.some(workspace => workspace.id === id && workspace.monitor && workspace.monitor !== monitor))
                ids.add(id);
        }
        if (monitor.name === keyboardScreen) {
            for (const rule of rules) {
                const id = String(rule.workspaceString);
                if (!rule.monitor && /^[1-9][0-9]*$/.test(id) && !live.some(workspace => workspace.id === Number(id))
                    && !rules.some(other => other.monitor && String(other.workspaceString) === id))
                    ids.add(Number(id));
            }
        }
        return [...ids].sort((a, b) => a - b).map(id => ({
            id,
            label: local && bound.includes(id) ? id - bound[0] + 1 : id,
            active: monitor.activeWorkspace?.id === id,
            windows: clients.filter(window => window.workspace.id === id)
        }));
    }

    function chooseWorkspace(id) {
        close();
        Qt.callLater(() => Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id} })`));
    }

    function chooseWindow(address) {
        close();
        Qt.callLater(() => {
            Hyprland.dispatch(`hl.dsp.focus({ window = "address:${address}" })`);
            Hyprland.dispatch("hl.dsp.window.bring_to_top()");
        });
    }

    function addTarget(item) { targets = [...targets, item]; }
    function removeTarget(item) {
        targets = targets.filter(target => target !== item);
        if (destination === item) destination = null;
    }

    function movePointer(window, position) {
        dragged = window;
        pointer = position;
        destination = targets.find(target => target.containsDesktopPoint(position)) ?? null;
    }

    function cancelDrag() {
        destination = null;
        dragged = null;
        if (open && refreshPending && !clientQuery.running) {
            refreshPending = false;
            Qt.callLater(overview.refresh);
        }
    }

    function drop() {
        const from = dragged;
        const to = destination?.workspaceId;
        cancelDrag();
        if (!from || !to || from.workspace.id === to) return;
        Hyprland.dispatch(`hl.dsp.window.move({ window = "address:${from.address}", workspace = ${to}, follow = false })`);
    }

    Connections {
        target: Hyprland
        enabled: overview.open
        function onRawEvent(event) {
            if (event.name === "configreloaded" && !ruleQuery.running) ruleQuery.running = true;
            if (/^(openwindow|closewindow|movewindow|movewindowv2|windowtitlev2|changefloatingmode|fullscreen|workspace|workspacev2|moveworkspace|moveworkspacev2|monitoradded|monitorremoved)$/.test(event.name))
                overview.refresh();
        }
    }

    Process {
        id: ruleQuery
        command: ["hyprctl", "-j", "workspacerules"]
        stdout: StdioCollector { id: ruleOutput }
        onExited: overview.rules = overview.parseList(ruleOutput.text)
            .filter(rule => rule.enabled !== false && /^[1-9][0-9]*$/.test(String(rule.workspaceString)))
    }

    Process {
        id: clientQuery
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector { id: clientOutput }
        onExited: {
            overview.clients = overview.parseList(clientOutput.text)
                .filter(window => window.mapped && !window.hidden && window.workspace?.id > 0
                                  && /^0x[0-9a-f]+$/i.test(window.address)
                                  && window.at?.length === 2 && window.size?.length === 2);
            overview.ready = true;
            if (overview.refreshPending && !overview.dragged) {
                overview.refreshPending = false;
                Qt.callLater(overview.refresh);
            }
        }
    }
}
