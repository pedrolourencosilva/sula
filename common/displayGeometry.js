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
