pragma Singleton
import QtQuick
import Quickshell

// The long lists under the pointer: of one inside another, only the inner one shows its line (Pedro, 2026-12-24).
Singleton {
    property var pointed: []
    function point(list, on) {
        const others = pointed.filter(one => one && one !== list);
        pointed = on ? others.concat([list]) : others;
    }
    function covers(list) {   // one inside it has the pointer
        return pointed.some(one => {
            for (let up = one?.parent; up; up = up.parent) if (up === list) return true;
            return false;
        });
    }
}
