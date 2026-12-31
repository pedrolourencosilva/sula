import QtQuick
import qs.common

// The sections of a menu. Off the bar each one is a plate of glass (`plates`, for MenuHost), with `gap` between what is in one and
// in the next; joined to the bar all are on one glass, and `gap` is only the space between them.
QtObject {
    property real apart: Place.apart   // from one piece with the bar (0) to off it (1), from MenuHost through the menu
    property real width: 0             // of the menu
    property var ends: []              // how far down each section goes in the column of the menu; the same as the one before: it is not there
    property int pad: 10               // over the first line of a plate and under its last one
    property int tail: pad             // under the last one of all
    readonly property int gap: from(Theme.sectionGap - 2)
    function from(space) { return Math.round(space + (2 * pad + between - space) * Math.max(0, Math.min(1, apart))); }
    readonly property int between: 8

    readonly property var plates: {
        const list = [];
        if (apart <= 0.5) return list;
        let before = 0;
        const last = ends[ends.length - 1];
        for (const end of ends) {
            const top = before > 0 ? before + 2 * pad + between : 0, bottom = end + pad + (end === last ? tail : pad);
            if (end > before && bottom > top) list.push(Qt.rect(0, top, width, bottom - top));
            before = Math.max(before, end);
        }
        return list;
    }

    // On the way from some plates to others (0 to 1): each goes to the ones nearest to it in order, over them or out of them.
    function blend(from, to, way) {
        if (way <= 0 || from.length === 0 || to.length === 0) return from;
        if (way >= 1) return to;
        const count = Math.max(from.length, to.length), mix = (a, b) => a + (b - a) * way, all = [];
        for (let i = 0; i < count; i++) {
            const a = from[Math.floor(i * from.length / count)], b = to[Math.floor(i * to.length / count)];
            all.push(Qt.rect(mix(a.x, b.x), mix(a.y, b.y), mix(a.width, b.width), mix(a.height, b.height)));
        }
        return all;
    }
}
