import QtQuick
import Quickshell
import Quickshell.Io
import "search.js" as Find

// How much each app is used, and each setting (">" before its id) and action ("!") from the launcher. Kept on the disk.
Scope {
    id: uses
    property var known: ({})   // { id: { count, time } }

    function remember(id) {
        const now = Date.now();
        known = Object.assign({}, known, { [id]: { count: Find.weight(known[id], now) + 1, time: now } });
        saved.setText(JSON.stringify(known) + "\n");
    }
    // The points of what was found by its words, with a few more for being used.
    function worth(points, id, now) { return points + Math.min(10, 3 * Math.log2(1 + Find.weight(known[id], now))); }

    FileView {
        id: saved
        path: Quickshell.env("HOME") + "/.config/sula/launches"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try { known = JSON.parse(saved.text()); } catch (e) {}   // the first time, there is none
    }
}
