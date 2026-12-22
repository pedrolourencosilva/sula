pragma Singleton
import QtQuick
import Quickshell

// The widgets on the desktop, in ~/.config/sula/widgets.json, by screen (the id of `Displays`, so those of
// an unplugged one wait for it):
//   { "screens": { "<id>": [ { "kind": "clock", "version": "digital", "size": "small",
//                              "corner": "top-left", "column": 0, "row": 0 } ] } }
// The cell is counted from the corner, so that another resolution keeps it. What is not known is left
// in the file and not drawn. Without the file there is none, and no window.
Singleton {
    readonly property var sizes: ({ small: [1, 1], wide: [2, 1], large: [2, 2] })   // in cells
    readonly property var kinds: ({                                     // their versions, and the sizes of each
        clock: { digital: ["small", "wide"], stacked: ["small"], hands: ["small"] },
        calendar: { next: ["small"], week: ["wide"], month: ["large"] },
        music: { cover: ["small"], track: ["wide", "large"] },
        system: { one: ["small"], four: ["small"], list: ["wide"] }   // "one" also says which: "value"
    })
    readonly property var values: ["cpu", "gpu", "temperature", "memory"]

    // What is offered, in order: the first one is the face of its pile in "Edit desktop".
    readonly property var catalog: [
        { kind: "clock", name: "Clock", symbol: Icons.clock, versions: [
            { name: "Digital", version: "digital", size: "small" }, { name: "Stacked", version: "stacked", size: "small" },
            { name: "Hands", version: "hands", size: "small" }, { name: "Wide", version: "digital", size: "wide" }] },
        { kind: "calendar", name: "Calendar", symbol: Icons.calendar, versions: [
            { name: "Next event", version: "next", size: "small" }, { name: "Week", version: "week", size: "wide" },
            { name: "Month", version: "month", size: "large" }] },
        { kind: "music", name: "Music", symbol: Icons.music, versions: [
            { name: "Cover", version: "cover", size: "small" }, { name: "Track", version: "track", size: "wide" },
            { name: "Large", version: "track", size: "large" }] },
        { kind: "system", name: "System", symbol: Icons.speed, versions: [
            { name: "Overview", version: "four", size: "small" }, { name: "CPU", version: "one", size: "small", value: "cpu" },
            { name: "GPU", version: "one", size: "small", value: "gpu" }, { name: "Temperature", version: "one", size: "small", value: "temperature" },
            { name: "Memory", version: "one", size: "small", value: "memory" }, { name: "List", version: "list", size: "wide" }]
            .filter(one => one.value === "gpu" ? Sensors.gpuAvailable : one.value === "temperature" ? Sensors.temperatureAvailable : true) }
    ]
    function look(kind, one) {   // what the file says of a version
        return Object.assign({ kind, version: one.version, size: one.size }, one.value ? { value: one.value } : {});
    }
    function isLook(widget, one) { return widget.version === one.version && widget.size === one.size && (one.value ?? "") === (widget.version === "one" ? widget.value : ""); }
    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b); }

    // Another version of one, where it is or in the nearest free cell. null: there is no room.
    function turned(widget, one, screen) {
        const next = Object.assign({}, widget, look(widget.kind, one));
        if (!one.value) delete next.value;
        const others = on(screen.name).filter(other => !same(other, widget)), at = place(next, screen);
        const to = nearest(next, Qt.point(at.x, at.y), others, screen);
        return to ? Object.assign(next, to) : null;
    }
    function change(connector, widget, next) {   // next null: away
        const list = on(connector), at = list.findIndex(other => same(other, widget));
        if (at < 0) return;
        list.splice(at, 1, ...(next ? [next] : []));
        put(connector, list);
    }

    readonly property var screens: {
        const found = file.current.screens;
        return found && typeof found === "object" && !Array.isArray(found) ? found : {};
    }

    function valid(widget) {
        return widget !== null && typeof widget === "object"
            && (kinds[widget.kind]?.[widget.version] ?? []).includes(widget.size)
            && (widget.kind !== "system" || widget.version !== "one" || values.includes(widget.value))
            && /^(top|bottom)-(left|right)$/.test(widget.corner)
            && [widget.column, widget.row].every(cell => Number.isInteger(cell) && cell >= 0);
    }

    function on(connector) {
        const id = Displays.outputs.find(output => output.enabled && output.connector === connector)?.id;
        const list = id === undefined ? null : screens[id];
        return Array.isArray(list) ? list.filter(valid) : [];
    }

    function span(cells) { return cells * Theme.widgetCell + (cells - 1) * Theme.widgetGap; }

    function topOf(screen) { return (Menus.bars.some(bar => bar.screen?.name === screen.name) ? Theme.barHeight : 0) + 2 * Theme.widgetGap; }
    function lastCell(widget, screen) {   // the farthest from its corner that it can have
        const [columns, rows] = sizes[widget.size], edge = 2 * Theme.widgetGap;
        const most = (room, cells) => Math.max(0, Math.floor((room + Theme.widgetGap) / (Theme.widgetCell + Theme.widgetGap)) - cells);
        return { column: most(screen.width - 2 * edge, columns), row: most(screen.height - topOf(screen) - edge, rows) };
    }

    // The free cell nearest to a point, for its top left corner. Counted from the corner of the screen that
    // is closest, or from another when nothing is free there. null: the screen is full.
    function nearest(widget, at, others, screen) {
        const taken = others.map(other => place(other, screen)), gap = Theme.widgetGap - 1;
        const free = p => !taken.some(t => p.x < t.x + t.width + gap && t.x < p.x + p.width + gap
                                        && p.y < t.y + t.height + gap && t.y < p.y + p.height + gap);
        const size = place(widget, screen), last = lastCell(widget, screen);
        const own = (at.y + size.height / 2 < screen.height / 2 ? "top-" : "bottom-") + (at.x + size.width / 2 < screen.width / 2 ? "left" : "right");
        for (const corners of [[own], ["top-left", "top-right", "bottom-left", "bottom-right"]]) {
            let best = null, least = Infinity;
            for (const corner of corners)
                for (let column = 0; column <= last.column; column++)
                    for (let row = 0; row <= last.row; row++) {
                        const p = place(Object.assign({}, widget, { corner, column, row }), screen);
                        const far = Math.hypot(p.x - at.x, p.y - at.y);
                        if (far < least && free(p)) { least = far; best = { corner, column, row }; }
                    }
            if (best) return best;
        }
        return null;
    }

    // The widgets of a screen, all of them. What is not known there stays in the file.
    function put(connector, widgets) {
        const id = Displays.outputs.find(output => output.enabled && output.connector === connector)?.id;
        if (id === undefined) return false;
        const strange = (Array.isArray(screens[id]) ? screens[id] : []).filter(widget => !valid(widget));
        return file.save({ screens: Object.assign({}, screens, { [id]: [...widgets, ...strange] }) });
    }

    // Where one goes on its screen, under the bar. Always whole: a small screen brings it in.
    function place(widget, screen) {
        const [columns, rows] = sizes[widget.size], step = Theme.widgetCell + Theme.widgetGap, edge = 2 * Theme.widgetGap;
        const top = topOf(screen);
        const width = span(columns), height = span(rows);
        const last = lastCell(widget, screen);
        const x = edge + step * Math.min(widget.column, last.column);
        const y = step * Math.min(widget.row, last.row);
        return Qt.rect(widget.corner.endsWith("left") ? x : screen.width - x - width,
                       widget.corner.startsWith("top") ? top + y : screen.height - edge - y - height, width, height);
    }

    ChoicesFile {
        id: file
        path: Quickshell.env("HOME") + "/.config/sula/widgets.json"
    }
}
