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
    property string sourceScreen: ""
    property rect home
    property point grip
    property var nearby: null
    property real proximity: 0
    property bool settling: false
    property string movedAddress: ""
    property bool returning: false
    readonly property rect flight: {
        if (!dragged) return Qt.rect(0, 0, 0, 0);
        const ratio = Math.max(0, shrink.value);
        const w = home.width * ratio, h = home.height * ratio;
        const x = pointer.x - grip.x * ratio, y = pointer.y - grip.y * ratio;
        const left = x + pullX.value;
        const top = y + pullY.value;
        const back = retreat.value;
        return Qt.rect(left + (home.x - left) * back, top + (home.y - top) * back,
                       w + (home.width - w) * back, h + (home.height - h) * back);
    }
    Spring {
        id: shrink
        target: {
            if (!overview.nearby || !overview.dragged) return 1;
            const box = overview.nearby;
            const fit = Math.min(1, (box.width - Theme.dockPadding) / overview.home.width,
                                  (box.height - Theme.dockPadding) / overview.home.height);
            return 1 - overview.proximity * (1 - Math.max(0, fit));
        }
        onRunningChanged: if (!running) overview.finishDrop()
    }
    // Smooth the offset from the pointer, not the pointer itself. Crossing
    // between adjacent slots then redirects the same motion without a jump.
    readonly property real attraction: nearby && (nearby.empty || settling) ? proximity : 0
    Spring {
        id: pullX
        target: overview.attraction * ((overview.nearby?.center.x ?? 0) - overview.pointer.x
                + (overview.grip.x - overview.home.width / 2) * shrink.target)
        onRunningChanged: if (!running) overview.finishDrop()
    }
    Spring {
        id: pullY
        target: overview.attraction * ((overview.nearby?.center.y ?? 0) - overview.pointer.y
                + (overview.grip.y - overview.home.height / 2) * shrink.target)
        onRunningChanged: if (!running) overview.finishDrop()
    }
    Spring {
        id: retreat
        target: overview.returning ? 1 : 0
        onRunningChanged: if (!running && overview.returning) overview.cancelDrag()
    }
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
        reconcile.stop();
        movedAddress = "";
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

    function beginDrag(window, screen, bounds, offset) {
        if (dragged) return;
        sourceScreen = screen;
        home = bounds;
        grip = offset;
        pointer = Qt.point(bounds.x + offset.x, bounds.y + offset.y);
        dragged = window;
    }

    function movePointer(position) {
        if (!dragged || settling || returning) return;
        pointer = position;
        let hit = null;
        let nearest = null, distance = Theme.overviewGap;
        for (const target of targets) {
            if (target.workspaceId === dragged.workspace.id || !target.onMonitor(position)) continue;
            const d = target.distanceTo(position);
            if (d === 0) hit = target;
            if (d < distance) {
                nearest = target;
                distance = d;
            }
        }
        destination = hit;
        if (nearest) nearby = nearest;
        proximity = 1 - distance / Theme.overviewGap;
    }

    function cancelDrag() {
        settling = false;
        returning = false;
        destination = null;
        dragged = null;
        nearby = null;
        proximity = 0;
        shrink.snap();
        pullX.snap();
        pullY.snap();
        retreat.snap();
        if (open && refreshPending && !clientQuery.running) {
            refreshPending = false;
            Qt.callLater(overview.refresh);
        }
    }

    function returnHome() {
        if (!dragged) return;
        settling = false;
        destination = null;
        returning = true;
    }

    function drop() {
        if (!dragged || returning || settling) return;
        if (!destination) {
            returnHome();
            return;
        }
        settling = true;
        finishDrop();
    }

    function finishDrop() {
        if (!settling || shrink.running || pullX.running || pullY.running) return;
        const from = dragged;
        const to = destination?.workspaceId;
        if (!from || !to || from.workspace.id === to) {
            cancelDrag();
            return;
        }
        // Keep the source hidden until Hyprland publishes the new layout.
        movedAddress = from.address;
        cancelDrag();
        Hyprland.dispatch(`hl.dsp.window.move({ window = "address:${from.address}", workspace = ${to}, follow = false })`);
        reconcile.restart();
    }

    // A refused move has no event. Restore the original preview in that case.
    Timer {
        id: reconcile
        interval: 500
        onTriggered: overview.refresh()
    }

    Connections {
        target: Hyprland
        enabled: overview.open
        function onRawEvent(event) {
            if (event.name === "configreloaded" && !ruleQuery.running) ruleQuery.running = true;
            if (/^(openwindow|closewindow|movewindow|movewindowv2|changefloatingmode|fullscreen|workspace|workspacev2|moveworkspace|moveworkspacev2|monitoradded|monitorremoved)$/.test(event.name))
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
            if (overview.dragged) {
                overview.refreshPending = true;
                return;
            }
            overview.clients = overview.parseList(clientOutput.text)
                .filter(window => window.mapped && !window.hidden && window.workspace?.id > 0
                                  && /^0x[0-9a-f]+$/i.test(window.address)
                                  && window.at?.length === 2 && window.size?.length === 2);
            reconcile.stop();
            overview.movedAddress = "";
            overview.ready = true;
            if (overview.refreshPending && !overview.dragged) {
                overview.refreshPending = false;
                Qt.callLater(overview.refresh);
            }
        }
    }
}
