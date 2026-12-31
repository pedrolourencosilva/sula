import QtQuick
import Quickshell
import qs.common.state

// The plates of a screen (a widget, or some joined), one window each. Each keeps its window while it lasts, also when it is changed or
// another goes; one taken away keeps it until it is out of sight.
Scope {
    id: scope
    required property var modelData
    readonly property var list: Widgets.plates(Widgets.shown(modelData))
        .map(plate => Object.assign(plate, { members: plate.members.map(m => Object.assign({}, m, { index: 0 })) }))   // the same wherever it is in the file
    property var found: ({})   // by key
    property var keys: []
    property int made: 0
    onListChanged: follow()
    Component.onCompleted: follow()

    // Let go by the hand (WidgetHand), at once, so that it can be taken again before it is there: each plate that changed gets a new window, and the old ones go once it is drawn. Changing the old
    // one instead showed it in its new place with its old size, for a frame.
    readonly property WidgetHand hand: WidgetHand { desktop: scope }
    property var coming: []
    property var going: []
    function settle() {
        if (going.length || coming.length) retire();
        hand.ready = false;
        const left = [...list], next = Object.assign({}, found), stay = [];
        for (const key of keys) {
            const at = left.findIndex(plate => Widgets.same(plate, found[key]));
            if (at >= 0) { left.splice(at, 1); stay.push(key); }
        }
        const added = left.map(plate => { const key = String(made++); next[key] = plate; return key; });
        going = keys.filter(key => !stay.includes(key));
        coming = added;
        found = next;
        keys = [...keys, ...added];
        if (added.length) late.restart(); else retire();
    }
    function seen(key) {
        if (!coming.includes(key)) return;
        coming = coming.filter(other => other !== key);
        if (!coming.length) retire();
    }
    function retire() {
        late.stop();
        const old = going;
        coming = [];
        going = [];
        keys = keys.filter(key => !old.includes(key));
        const next = Object.assign({}, found);
        old.forEach(key => delete next[key]);
        found = next;
        hand.settled();
    }
    Timer { id: late; interval: 500; onTriggered: scope.retire() }

    function follow() {
        if (hand.busy || coming.length) return;   // once it is in its place
        const next = {}, left = [...list], old = keys.filter(key => found[key]);
        const take = (key, fits) => { const at = left.findIndex(fits); if (at >= 0) next[key] = left.splice(at, 1)[0]; };
        old.forEach(key => take(key, plate => Widgets.same(plate, found[key])));
        old.filter(key => !next[key]).forEach(key => take(key, plate => plate.members[0].widget.kind === found[key].members[0].widget.kind));
        const added = left.map(plate => { const key = String(made++); next[key] = plate; return key; });
        found = next;
        if (added.length) keys = [...keys, ...added];
    }
    function drop(key) { if (!found[key]) keys = keys.filter(other => other !== key); }

    Variants {
        model: scope.keys
        WidgetWindow { screen: scope.modelData; desktop: scope }
    }
}
