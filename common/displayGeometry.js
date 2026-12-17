.pragma library

function resolutions(modes) {
    const groups = [];
    for (const mode of modes) {
        const match = /^([1-9]\d*)x([1-9]\d*)@(\d+(?:\.\d+)?)Hz$/.exec(mode);
        if (!match)
            continue;
        const width = Number(match[1]);
        const height = Number(match[2]);
        const rate = Number(match[3]);
        if (!Number.isSafeInteger(width) || !Number.isSafeInteger(height)
                || !Number.isFinite(rate) || rate <= 0)
            continue;
        let group = groups.find(item => item.width === width && item.height === height);
        if (!group) {
            group = { width, height, rates: [] };
            groups.push(group);
        }
        if (!group.rates.includes(rate))
            group.rates.push(rate);
    }
    return groups;
}

// Hyprland can report more decimals for the active rate than in availableModes.
// Only reconcile readback, never round a submitted rate to a nearby choice.
function currentRate(groups, geometry) {
    if (!geometry || !Number.isFinite(geometry.refreshRate))
        return null;
    const group = groups.find(item => item.width === geometry.width && item.height === geometry.height);
    if (!group)
        return null;
    const rate = geometry.refreshRate;
    if (group.rates.includes(rate))
        return rate;
    const matches = group.rates.filter(hz => Math.abs(hz - rate) <= 0.005000001);
    return matches.length === 1 ? matches[0] : null;
}

function wholeSize(width, height, scale) {
    if (!Number.isFinite(scale) || scale <= 0)
        return null;
    const w = Math.round(width / scale);
    const h = Math.round(height / scale);
    if (w < 1 || h < 1 || !Number.isSafeInteger(w) || !Number.isSafeInteger(h)
            || Math.abs(width / scale - w) > 1e-7 || Math.abs(height / scale - h) > 1e-7)
        return null;
    return { width: w, height: h };
}

// Hyprland reports a scale with seven decimals: 5/3 comes back as 1.6666666.
function exactScale(scale) {
    const exact = Math.round(scale * 120) / 120;
    return Math.abs(scale - exact) < 1e-6 ? exact : scale;
}

function scales(width, height, current) {
    const values = [];
    // Wayland fractional scale units, from 100% to 400%.
    for (let units = 120; units <= 480; ++units) {
        const scale = units / 120;
        if (wholeSize(width, height, scale))
            values.push(scale);
    }
    if (!values.includes(current) && wholeSize(width, height, current)) {
        values.push(current);
        values.sort((a, b) => a - b);
    }
    return values;
}

function logicalSize(output, width, height, rate, scale, transform) {
    if (!output || !Number.isInteger(transform) || transform < 0 || transform > 7)
        return null;
    const group = output.resolutions.find(item => item.width === width && item.height === height);
    if (!group || !group.rates.includes(rate) || !group.scales.includes(scale))
        return null;
    const size = wholeSize(width, height, scale);
    return size && transform % 2 ? { width: size.height, height: size.width } : size;
}

// A shared edge needs at least one logical pixel on the other axis.
function touches(a, b) {
    const w = Math.min(a.x + a.width, b.x + b.width) - Math.max(a.x, b.x);
    const h = Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y);
    return (w === 0 && h > 0) || (h === 0 && w > 0);
}

function components(rects) {
    const remaining = rects.slice();
    const groups = [];
    while (remaining.length) {
        const group = [remaining.shift()];
        for (let i = 0; i < group.length; ++i) {
            for (let j = remaining.length - 1; j >= 0; --j) {
                if (touches(group[i], remaining[j]))
                    group.push(remaining.splice(j, 1)[0]);
            }
        }
        groups.push(group);
    }
    return groups;
}

// Translate the whole island. Along a side, the closest legal offset is
// either the requested one, a contact limit, or the edge of an obstacle.
function nearest(island, fixed, tolerance, targets = fixed) {
    let best = null;
    function fits(dx, dy) {
        return island.every(a => fixed.every(b =>
            a.x + dx >= b.x + b.width || a.x + dx + a.width <= b.x
            || a.y + dy >= b.y + b.height || a.y + dy + a.height <= b.y));
    }

    function sides(axis, size, along, length) {
        const offsets = new Set([0]);
        for (const a of island) {
            for (const b of fixed) {
                offsets.add(b[along] - a[along] - a[length]);
                offsets.add(b[along] - a[along] + b[length]);
            }
        }
        for (const a of island) {
            for (const b of targets) {
                const start = b[along] - a[along];
                const end = start + b[length] - a[length];
                const low = start - a[length] + 1;
                const high = start + b[length] - 1;
                const delta = b[axis] - a[axis];
                for (const normal of [delta - a[size], delta + b[size]]) {
                    for (const offset of offsets) {
                        const slide = Math.max(low, Math.min(high, offset));
                        const distance = normal ** 2 + slide ** 2;
                        if (best && distance >= best.distance)
                            continue;
                        const dx = axis === "x" ? normal : slide;
                        const dy = axis === "x" ? slide : normal;
                        if (fits(dx, dy))
                            best = { dx, dy, distance, along, start, end };
                    }
                }
            }
        }
    }

    sides("x", "width", "y", "height");
    sides("y", "height", "x", "width");
    // Apply the weak pull only after choosing the closest unobstructed side.
    if (best && tolerance > 0) {
        const slide = best.along === "x" ? "dx" : "dy";
        const middle = Math.round((best.start + best.end) / 2);
        let gap = Infinity;
        for (const offset of [best.start, middle, best.end]) {
            const diff = Math.abs(offset - best[slide]);
            if (diff <= tolerance && diff < gap
                    && fits(slide === "dx" ? offset : best.dx, slide === "dy" ? offset : best.dy)) {
                best.aligned = offset;
                gap = diff;
            }
        }
        if (gap < Infinity)
            best[slide] = best.aligned;
    }
    return best;
}

function arrangement(outputs, id, x, y, tolerance, mode) {
    if (!Number.isFinite(x) || !Number.isFinite(y)
            || !Number.isFinite(tolerance) || tolerance < 0)
        return null;
    const rects = [];
    for (const output of outputs) {
        if (!output.enabled || output.mirrorOf)
            continue;
        const g = output.geometry;
        const moving = output.id === id;
        const m = moving && mode !== null ? mode : g;
        const size = logicalSize(output, m.width, m.height,
                                 m === g ? output.currentRate : m.rate, m.scale, m.transform);
        const left = moving ? Math.round(x) : g.x;
        const top = moving ? Math.round(y) : g.y;
        if (!size || !Number.isSafeInteger(left) || !Number.isSafeInteger(top))
            return null;
        rects.push({ id: output.id, x: left, y: top, width: size.width, height: size.height });
    }
    const moved = rects.find(r => r.id === id);
    if (!moved)
        return null;
    const fixed = rects.filter(r => r !== moved);
    if (!fixed.length)
        return rects;
    for (const a of fixed) {
        if (fixed.some(b => a !== b && a.x < b.x + b.width && a.x + a.width > b.x
                && a.y < b.y + b.height && a.y + a.height > b.y))
            return null;
    }
    const drop = nearest([moved], fixed, tolerance);
    moved.x += drop.dx;
    moved.y += drop.dy;

    // Keep the landing site fixed. Bring disconnected groups in by the
    // smallest translation, joining any extra contacts after each move.
    while (true) {
        const [anchor, ...islands] = components([moved, ...fixed]);
        if (!islands.length)
            return rects;
        let next = null;
        for (const island of islands) {
            const obstacles = rects.filter(r => !island.includes(r));
            const shift = nearest(island, obstacles, 0, anchor);
            if (shift && (!next || shift.distance < next.distance))
                next = { island, dx: shift.dx, dy: shift.dy, distance: shift.distance };
        }
        if (!next)
            return null;
        for (const r of next.island) {
            r.x += next.dx;
            r.y += next.dy;
        }
    }
}
