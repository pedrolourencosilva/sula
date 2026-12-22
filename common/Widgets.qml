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

    // Where one goes on its screen, under the bar. Always whole: a small screen brings it in.
    function place(widget, screen) {
        const [columns, rows] = sizes[widget.size], step = Theme.widgetCell + Theme.widgetGap, edge = 2 * Theme.widgetGap;
        const top = (Menus.bars.some(bar => bar.screen?.name === screen.name) ? Theme.barHeight : 0) + edge;
        const width = span(columns), height = span(rows);
        const most = (room, cells) => Math.max(0, Math.floor((room + Theme.widgetGap) / step) - cells);
        const x = edge + step * Math.min(widget.column, most(screen.width - 2 * edge, columns));
        const y = step * Math.min(widget.row, most(screen.height - top - edge, rows));
        return Qt.rect(widget.corner.endsWith("left") ? x : screen.width - x - width,
                       widget.corner.startsWith("top") ? top + y : screen.height - edge - y - height, width, height);
    }

    ChoicesFile {
        id: file
        path: Quickshell.env("HOME") + "/.config/sula/widgets.json"
    }
}
