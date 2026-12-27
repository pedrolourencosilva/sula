import QtQuick
import qs.common
import qs.common.state

// The keyboard in a menu, over the shortcuts of its window. What can be chosen says so with `takesKeys`, and has `picked` and
// `press()`; some also `step(by)` (a slider), `offer()` (a right click menu; with `more`, the right arrow opens it too), `turned`
// (a line that unfolds) or `inner` (more to choose in it). They are found when a key is pressed, in the order they are drawn:
// nothing is kept up to date meanwhile.
Item {
    id: keys
    property bool on: false
    property Item root: null       // the menu
    property var popup: null       // its right click menu: while open, the keys are its own
    property bool shortcuts: true  // false: its window hands the keys over with `key()`
    signal leave()                 // Escape

    property Item picked: null
    onRootChanged: pick(null)
    onOnChanged: if (!on) pick(null)
    Component.onDestruction: Menus.keyed = false

    function pick(item) {
        Menus.keyed = item !== null;   // first: the lines read it as they change
        if (picked) picked.picked = false;
        picked = item;
        if (!item) return;
        item.picked = true;
        reveal(item);
    }
    function pointerMoved() { if (Menus.keyed) { pick(null); popup?.pick?.(-1); Menus.keyed = false; } }

    function stops(item, found = []) {
        if (!item || !item.visible || !item.enabled || item.opacity < 0.01) return found;
        if (item.takesKeys !== undefined) {
            if (item.takesKeys) found.push(item);
            for (const child of item.inner ?? []) stops(child, found);
            return found;
        }
        if (item.contentHeight !== undefined && item.open === false) return found;   // an Unfold that closes
        // A list makes its lines in any order
        const inside = item instanceof ListView ? Array.from(item.contentItem.children).sort((a, b) => a.y - b.y) : item.children;
        for (const child of inside) stops(child, found);
        return found;
    }
    function foldOf(item) {
        for (let up = item?.parent; up && up !== root; up = up.parent) if (up.open === true && up.contentHeight !== undefined) return up;
        return null;
    }
    function opener(item, all) {   // the line that unfolded the list it is in
        if (item.opener !== undefined) return item.opener;
        const fold = foldOf(item);
        if (!fold) return null;
        for (let i = all.indexOf(item) - 1; i >= 0; i--) if (all[i].turned === true && foldOf(all[i]) !== fold) return all[i];
        return null;
    }
    function together(a, b) {   // side by side: at the same height for half of the shorter one. One may be beside several rows
        return a.parent === b.parent && Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y) > Math.min(a.height, b.height) / 2;
    }

    function move(by) {
        const all = stops(root);
        if (all.length === 0) return;
        const from = all.indexOf(picked) >= 0 ? all.indexOf(picked) : all.findIndex(item => item.pointed === true);
        if (from < 0) { pick(by > 0 ? all[0] : all[all.length - 1]); return; }
        let to = from + by;
        while (all[to] && together(all[to], all[from])) to += by;
        if (!all[to]) { pick(all[from]); return; }   // the last one: it stays
        const middle = all[from].x + all[from].width / 2, away = item => Math.abs(item.x + item.width / 2 - middle);
        const row = all.filter(item => together(item, all[to]) && !together(item, all[from]));
        pick(all[from].parent !== all[to].parent ? (by > 0 ? row[0] : row[row.length - 1])
            : row.reduce((best, item) => away(item) < away(best) ? item : best));
    }
    function sideways(by) {   // false when there is nothing on that side
        if (!picked) { if (root?.turnPage) root.turnPage(by); return false; }
        if (picked.step) { picked.step(by); return true; }
        const all = stops(root), near = item => (item.x - picked.x) * by;
        const next = all.filter(item => near(item) > 0 && together(item, picked)).reduce((best, item) => !best || near(item) < near(best) ? item : best, null);
        if (next) { pick(next); return true; }
        if (picked.arrow === true && picked.turned === (by < 0)) { picked.press(); return true; }
        if (picked.folds === true && picked.turned === (by < 0)) { picked.fold(); return true; }   // one that also opens something
        if (by > 0 && picked.more === true) { picked.offer(); return true; }
        if (by < 0) { const line = opener(picked, all); if (line) { line.press(); pick(line); return true; } }
        return false;
    }
    function press() {
        if (!picked) return;
        const line = opener(picked, stops(root));
        picked.press();
        Qt.callLater(() => {   // it may have gone with its list: back to the line that opened it
            const all = stops(root);
            if (picked && all.includes(picked)) return;
            if (keys.on && line && all.includes(line)) pick(line);
            else pick(null);
        });
    }

    // What is picked in a list that scrolls comes into sight, short of the part that fades
    property Flickable view: null
    QuickSpring { id: scroll; moves: true; quick: true; onValueChanged: if (running && keys.view) keys.view.contentY = value }
    function reveal(item) {
        const first = stops(root)[0] === item;   // with what is above it, a title
        for (let up = item.parent; up; up = up.parent) {
            if (!(up instanceof Flickable) || up.contentHeight <= up.height) continue;
            const y = item.mapToItem(up.contentItem, 0, 0).y, margin = Theme.settingsMargin, now = scroll.running && view === up ? scroll.target : up.contentY;
            const to = first ? 0 : Math.max(0, Math.min(up.contentHeight - up.height, Math.max(Math.min(now, y - margin), y + item.height + margin - up.height)));
            if (to === now) continue;   // the page around it may still have to move
            if (view !== up || !scroll.running) { scroll.stop(); scroll.velocity = 0; view = up; scroll.value = up.contentY; }
            scroll.target = to;
            scroll.start();
            return;
        }
    }

    function key(name) {
        if (popup?.open) { popup.take(name); return; }
        if (name === "escape") leave();
        else if (name === "up" || name === "down") move(name === "up" ? -1 : 1);
        else if (name === "left" || name === "right") sideways(name === "left" ? -1 : 1);
        else if (name === "enter") press();
        else if (name === "menu") picked?.offer?.();
    }
    MenuShortcuts { on: keys.on && keys.shortcuts; onPressed: name => keys.key(name) }
}
