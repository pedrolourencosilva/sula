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
