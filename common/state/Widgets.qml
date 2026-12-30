pragma Singleton
import QtQuick
import Quickshell
import qs.common
import qs.common.options
import qs.services

// The widgets on the desktop, in ~/.config/sula/widgets.json, by screen (the id of `Displays`, so those of
// an unplugged one wait for it):
//   { "screens": { "<id>": [ { "kind": "clock", "version": "digital", "size": "small",
//                              "corner": "top-left", "column": 0, "row": 0 } ] } }
// Those with the same "group" are joined: one plate, when they fill a rectangle and have the same corner.
// The cell is counted from the corner, so that another resolution keeps it. What is not known is left
// in the file and not drawn. Without the file there is none, and no window.
Singleton {
    readonly property var sizes: ({ small: [1, 1], wide: [2, 1], large: [2, 2] })   // in cells
    readonly property var kinds: ({                                     // their versions, and the sizes of each
        clock: { digital: ["small", "wide"], stacked: ["small"], hands: ["small"] },
        calendar: { next: ["small"], week: ["wide"], month: ["large"] },
        music: { cover: ["small"], track: ["wide", "large"] },
        system: { one: ["small"], four: ["small"], list: ["wide"] },   // "one" also says which: "value"
        weather: { now: ["small"], hours: ["wide"], days: ["wide"], all: ["large"] }
    })
    readonly property var values: ["cpu", "gpu", "temperature", "memory"]

    // What is offered, in order: the first one is the face of its pile in "Edit bar & widgets".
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
            .filter(one => one.value === "gpu" ? Sensors.gpuAvailable : one.value === "temperature" ? Sensors.temperatureAvailable : true) },
        { kind: "weather", name: "Weather", symbol: Icons.partlyCloudy, versions: [
            { name: "Now", version: "now", size: "small" }, { name: "Hours", version: "hours", size: "wide" },
            { name: "Days", version: "days", size: "wide" }, { name: "Large", version: "all", size: "large" }] }
    ]
    function look(kind, one) {   // what the file says of a version
        return Object.assign({ kind, version: one.version, size: one.size }, one.value ? { value: one.value } : {});
    }
    function isLook(widget, one) { return widget.version === one.version && widget.size === one.size && (one.value ?? "") === (widget.version === "one" ? widget.value : ""); }
    function same(a, b) { return plain(a) === plain(b); }
    function plain(value) {   // Qt changes the order of the names as it hands an object over
        return JSON.stringify(value, (name, of) => of && typeof of === "object" && !Array.isArray(of)
            ? Object.keys(of).sort().reduce((all, key) => { all[key] = of[key]; return all; }, {}) : of);
    }

    // Another version of one, where it is or in the nearest free cell: the list with it. Joined, another size
    // leaves its plate. null: there is no room.
    function turned(list, index, one, screen) {
        const old = list[index], next = Object.assign({}, old, look(old.kind, one));
        if (!one.value) delete next.value;
        if (next.size === old.size) return list.map((widget, i) => i === index ? next : widget);
        const loose = loosen(list, index);
        if (old.group !== undefined) delete next.group;
        const taken = plates(loose.filter((widget, i) => i !== index)).map(plate => box(plate, screen)), at = place(next, screen);
        const to = nearest(sizes[next.size], Qt.point(at.x, at.y), taken, screen);
        return to ? loose.map((widget, i) => i === index ? Object.assign(next, to) : widget) : null;
    }

    // --- plates: a widget, or some joined ---
    // { group, corner, column, row, columns, rows, members: [{ index, widget, x, y, width, height }] }, the
    // members in cells from the top left of the plate.
    function plates(list) {
        const found = [], groups = {};
        const single = index => found.push(whole([list[index]], [index]));
        list.forEach((widget, index) => { if (widget.group) groups[widget.group] = [...(groups[widget.group] ?? []), index]; else single(index); });
        for (const group in groups) {
            const plate = groups[group].length > 1 ? whole(groups[group].map(index => list[index]), groups[group]) : null;
            if (plate) found.push(Object.assign(plate, { group }));
            else groups[group].forEach(single);
        }
        return found;
    }
    function whole(widgets, indexes) {   // the plate they make, or null: not a rectangle
        const corner = widgets[0].corner;
        if (widgets.some(widget => widget.corner !== corner)) return null;
        const spots = widgets.map(widget => ({ c: widget.column, r: widget.row, w: sizes[widget.size][0], h: sizes[widget.size][1] }));
        const column = Math.min(...spots.map(s => s.c)), row = Math.min(...spots.map(s => s.r));
        const columns = Math.max(...spots.map(s => s.c + s.w)) - column, rows = Math.max(...spots.map(s => s.r + s.h)) - row;
        if (spots.reduce((sum, s) => sum + s.w * s.h, 0) !== columns * rows) return null;
        if (spots.some((a, i) => spots.some((b, j) => i < j && a.c < b.c + b.w && b.c < a.c + a.w && a.r < b.r + b.h && b.r < a.r + a.h))) return null;
        return { group: "", corner, column, row, columns, rows, members: spots.map((s, i) => ({ index: indexes[i], widget: widgets[i],
            x: corner.endsWith("left") ? s.c - column : column + columns - s.c - s.w,
            y: corner.startsWith("top") ? s.r - row : row + rows - s.r - s.h, width: s.w, height: s.h })) };
    }
    // Those of a screen as they show there. One that a smaller screen brings in over another goes to the nearest
    // free place instead; the file keeps where it was, until something is changed.
    function shown(screen) {
        const list = on(screen.name), next = [...list], taken = [];
        const fits = plate => { const last = lastCell([plate.columns, plate.rows], screen); return plate.column <= last.column && plate.row <= last.row; };
        const all = plates(list);
        for (const plate of [...all.filter(fits), ...all.filter(plate => !fits(plate))]) {
            const last = lastCell([plate.columns, plate.rows], screen), at = box(plate, screen);
            const to = free(at, taken) ? null : nearest([plate.columns, plate.rows], at, taken, screen);
            const spot = to ?? { corner: plate.corner, column: Math.min(plate.column, last.column), row: Math.min(plate.row, last.row) };
            taken.push(box(Object.assign({}, plate, spot), screen));
            seat(plate, spot).forEach((cell, i) => next[plate.members[i].index] = Object.assign({}, plate.members[i].widget, cell));
        }
        return next;
    }
    // The members of a plate, on its new place: only what changes in each.
    function seat(plate, spot) {
        return plate.members.map(m => ({ corner: spot.corner,
            column: spot.column + (spot.corner.endsWith("left") ? m.x : plate.columns - m.x - m.width),
            row: spot.row + (spot.corner.startsWith("top") ? m.y : plate.rows - m.y - m.height) }));
    }
    function newGroup(list) {
        let n = 1;
        while (list.some(widget => widget?.group === "g" + n)) n++;
        return "g" + n;
    }
    // The list with one of them out of its plate. The rest stays joined in the largest rectangles it makes.
    function loosen(list, index) {
        const group = list[index].group, next = [...list];
        if (group === undefined) return next;
        const bare = widget => { const copy = Object.assign({}, widget); delete copy.group; return copy; };
        let left = next.map((widget, i) => i).filter(i => next[i].group === group && i !== index), first = true;
        next[index] = bare(next[index]);
        while (left.length) {
            const all = left.map(i => next[i]), edges = (from, to) => [...new Set(all.map(from))].reduce((pairs, a) => [...pairs, ...[...new Set(all.map(to))].map(b => [a, b])], []);
            let best = [left[0]], most = 0;
            for (const [c0, c1] of edges(w => w.column, w => w.column + sizes[w.size][0]))
                for (const [r0, r1] of edges(w => w.row, w => w.row + sizes[w.size][1])) {
                    const inside = left.filter(i => next[i].column >= c0 && next[i].column + sizes[next[i].size][0] <= c1
                                                 && next[i].row >= r0 && next[i].row + sizes[next[i].size][1] <= r1);
                    if (inside.length > 1 && (c1 - c0) * (r1 - r0) > most && whole(inside.map(i => next[i]), inside)) { best = inside; most = (c1 - c0) * (r1 - r0); }
                }
            left = left.filter(i => !best.includes(i));
            const id = first ? group : newGroup(next);
            best.forEach(i => next[i] = best.length > 1 ? Object.assign({}, next[i], { group: id }) : bare(next[i]));
            if (best.length > 1) first = false;
        }
        return next;
    }
    function inside(member) {   // where it is in its plate, in pixels
        const step = Theme.widgetCell + Theme.widgetGap;
        return Qt.rect(member.x * step, member.y * step, span(member.width), span(member.height));
    }
    function lines(plate) {   // between its members
        const found = [], gap = Theme.widgetGap;
        for (const a of plate.members)
            for (const b of plate.members) {
                const p = inside(a), q = inside(b);
                const top = Math.max(p.y, q.y), low = Math.min(p.y + p.height, q.y + q.height), left = Math.max(p.x, q.x), right = Math.min(p.x + p.width, q.x + q.width);
                if (a.x + a.width === b.x && low > top) found.push(Qt.rect(p.x + p.width + gap / 2, top + gap, 1, low - top - 2 * gap));
                if (a.y + a.height === b.y && right > left) found.push(Qt.rect(left + gap, p.y + p.height + gap / 2, right - left - 2 * gap, 1));
            }
        return found;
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
            && (widget.group === undefined || typeof widget.group === "string" && widget.group !== "")
            && [widget.column, widget.row].every(cell => Number.isInteger(cell) && cell >= 0);
    }

    function on(connector) {
        const id = Displays.outputs.find(output => output.enabled && output.connector === connector)?.id;
        const list = id === undefined ? null : screens[id];
        return Array.isArray(list) ? list.filter(valid) : [];
    }

    function span(cells) { return cells * Theme.widgetCell + (cells - 1) * Theme.widgetGap; }

    function edgeOf(screen, side) { return ((Place.next?.bar ?? Place.bar) === side ? Place.edge(screen) : 0) + 2 * Theme.widgetGap; }   // free at each side of the screen, past the bar
    function lastCell(cells, screen) {   // the farthest from its corner that so many can be
        const most = (room, count) => Math.max(0, Math.floor((room + Theme.widgetGap) / (Theme.widgetCell + Theme.widgetGap)) - count);
        return { column: most(screen.width - edgeOf(screen, "left") - edgeOf(screen, "right"), cells[0]),
                 row: most(screen.height - edgeOf(screen, "top") - edgeOf(screen, "bottom"), cells[1]) };
    }

    // The free place nearest to a point, for the top left corner of so many cells. Counted from the corner of the
    // screen that is closest, or from any other when that puts it in line with one that is there: the cells of two
    // corners do not meet in the middle, and past it nothing could go right under another. null: the screen is full.
    function nearest(cells, at, taken, screen) {
        const [columns, rows] = cells, width = span(columns), height = span(rows), last = lastCell(cells, screen);
        const own = (at.y + height / 2 < screen.height / 2 ? "top-" : "bottom-") + (at.x + width / 2 < screen.width / 2 ? "left" : "right");
        const step = Theme.widgetCell + Theme.widgetGap, [first, low, start, end] = ["top", "bottom", "left", "right"].map(side => edgeOf(screen, side));   // as in box(), read once: this runs while dragging
        for (const anywhere of [false, true]) {
            let best = null, least = Infinity;
            for (const corner of [own, ...["top-left", "top-right", "bottom-left", "bottom-right"].filter(corner => corner !== own)])
                for (let column = 0; column <= last.column; column++)
                    for (let row = 0; row <= last.row; row++) {
                        const x = corner.endsWith("left") ? start + step * column : screen.width - end - step * column - width;
                        const y = corner.startsWith("top") ? first + step * row : screen.height - low - step * row - height;
                        const far = Math.hypot(x - at.x, y - at.y), p = { x, y, width, height };
                        if (far < least && (anywhere || corner === own || far < 1 || beside(p, taken)) && free(p, taken)) { least = far; best = { corner, column, row }; }
                    }
            if (best) return best;
        }
        return null;
    }
    function beside(p, taken) {   // against another, with only the gap between them, and on its cells
        const step = Theme.widgetCell + Theme.widgetGap, gap = Theme.widgetGap;
        const next = (a, long, b, wide) => Math.abs(a + long + gap - b) < 1 || Math.abs(b + wide + gap - a) < 1;
        const level = (a, long, b, wide) => a < b + wide && b < a + long && Math.abs((a - b) / step - Math.round((a - b) / step)) * step < 1;
        return taken.some(t => next(p.x, p.width, t.x, t.width) && level(p.y, p.height, t.y, t.height)
                            || next(p.y, p.height, t.y, t.height) && level(p.x, p.width, t.x, t.width));
    }
    function free(p, taken) {
        const gap = Theme.widgetGap - 1;
        return !taken.some(t => p.x < t.x + t.width + gap && t.x < p.x + p.width + gap && p.y < t.y + t.height + gap && t.y < p.y + p.height + gap);
    }

    // Where so many cells, held at a point, would join a plate as long as one of their sides: the one they cover most,
    // by a quarter of a cell or more, up to all of it, on the side they are moved towards. Against it, or a little over
    // it, they only stand side by side: joining from the edge made plates nobody wanted.
    function joint(cells, at, plates, screen) {
        const [columns, rows] = cells, width = span(columns), height = span(rows), last = lastCell(cells, screen);
        const into = Theme.widgetCell * 0.25, level = Theme.widgetCell * 0.4;
        const boxes = plates.map(plate => box(plate, screen));
        const over = boxes.map(p => Math.max(0, Math.min(p.x + p.width, at.x + width) - Math.max(p.x, at.x)) * Math.max(0, Math.min(p.y + p.height, at.y + height) - Math.max(p.y, at.y)));
        for (const i of plates.map((_, i) => i).filter(i => over[i] > 0).sort((a, b) => over[b] - over[a])) {
            const plate = plates[i], p = boxes[i], left = plate.corner.endsWith("left"), top = plate.corner.startsWith("top");
            const x = at.x + width / 2 - p.x - p.width / 2, y = at.y + height / 2 - p.y - p.height / 2;   // from its middle
            const wide = (p.width + width) / 2, high = (p.height + height) / 2;   // where they no longer touch
            const sides = [];   // how far towards it, from 0 in the middle to 1, how deep, how far from level, and the cell
            const beside = (right) => ({ corner: plate.corner, row: plate.row, column: right === left ? plate.column + plate.columns : plate.column - columns });
            const along = (below) => ({ corner: plate.corner, column: plate.column, row: below === top ? plate.row + plate.rows : plate.row - rows });
            if (rows === plate.rows) sides.push([x / wide, wide - x, y, beside(true)], [-x / wide, wide + x, y, beside(false)]);
            if (columns === plate.columns) sides.push([y / high, high - y, x, along(true)], [-y / high, high + y, x, along(false)]);
            let best = null, most = -Infinity;
            for (const [towards, deep, off, cell] of sides) {
                if (deep < into || Math.abs(off) > level || towards <= most || towards < -0.25) continue;   // the far side only about the middle, when the near one is taken
                if (cell.column < 0 || cell.row < 0 || cell.column > last.column || cell.row > last.row) continue;
                if (!free(box(Object.assign({ columns, rows }, cell), screen), boxes.filter((_, j) => j !== i))) continue;
                most = towards;
                best = Object.assign(cell, { plate });
            }
            if (best) return best;
        }
        return null;
    }

    // Where so many cells, held at a point, go when let go: joined to one of the plates, with what they would make, or alone in
    // the nearest free place. null: there is no room.
    function landing(cells, at, plates, screen) {
        const joint = Widgets.joint(cells, at, plates, screen);
        const to = joint ?? nearest(cells, at, plates.map(plate => box(plate, screen)), screen);
        if (!to) return null;
        const rect = box(Object.assign({ columns: cells[0], rows: cells[1] }, to), screen);
        let beside = null, union = null;
        if (joint) {
            beside = box(joint.plate, screen);
            const x = Math.min(beside.x, rect.x), y = Math.min(beside.y, rect.y);
            union = Qt.rect(x, y, Math.max(beside.x + beside.width, rect.x + rect.width) - x, Math.max(beside.y + beside.height, rect.y + rect.height) - y);
        }
        return Object.assign({ rect, beside, union }, to);
    }
    // The list once those held (their indexes: one alone, or a whole plate) are let go there. `known`: groups still in use
    function landed(list, held, to, known = []) {
        const next = [...list];
        const mine = held.length > 1 ? plates(list).find(plate => plate.members.some(m => m.index === held[0])) : whole([list[held[0]]], [held[0]]);
        const order = mine.members.map(m => m.index);
        seat(mine, to).forEach((spot, i) => next[order[i]] = Object.assign({}, next[order[i]], spot));
        if (!to.plate) return next;
        const group = to.plate.group || mine.group || newGroup([...next, ...known.map(group => ({ group }))]);
        for (const i of [...to.plate.members.map(m => m.index), ...order]) next[i] = Object.assign({}, next[i], { group });
        return next;
    }
    // Held by its middle a plate goes whole; by the rest of it, only the widget there, out of the plate.
    function middle(plate, x, y) {   // in pixels from its corner
        const width = span(plate.columns), height = span(plate.rows);
        return plate.members.length > 1 && Math.abs(x - width / 2) < width / 4 && Math.abs(y - height / 2) < height / 4;
    }

    // The widgets of a screen, all of them. What is not known there stays in the file.
    function put(connector, widgets) {
        const id = Displays.outputs.find(output => output.enabled && output.connector === connector)?.id;
        if (id === undefined) return false;
        const strange = (Array.isArray(screens[id]) ? screens[id] : []).filter(widget => !valid(widget));
        return file.save({ screens: Object.assign({}, screens, { [id]: [...widgets, ...strange] }) });
    }

    // Where a plate goes on its screen, clear of the bar. Always whole: a small screen brings it in.
    function box(plate, screen) {
        const step = Theme.widgetCell + Theme.widgetGap;
        const width = span(plate.columns), height = span(plate.rows), last = lastCell([plate.columns, plate.rows], screen);
        const x = step * Math.min(plate.column, last.column), y = step * Math.min(plate.row, last.row);
        return Qt.rect(plate.corner.endsWith("left") ? edgeOf(screen, "left") + x : screen.width - edgeOf(screen, "right") - x - width,
                       plate.corner.startsWith("top") ? edgeOf(screen, "top") + y : screen.height - edgeOf(screen, "bottom") - y - height, width, height);
    }
    function place(widget, screen) {   // of one alone
        const [columns, rows] = sizes[widget.size];
        return box({ corner: widget.corner, column: widget.column, row: widget.row, columns, rows }, screen);
    }

    ChoicesFile {
        id: file
        path: Quickshell.env("HOME") + "/.config/sula/widgets.json"
    }
}
