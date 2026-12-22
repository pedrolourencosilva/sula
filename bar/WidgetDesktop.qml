import QtQuick
import Quickshell
import qs.common

// The widgets of a screen, one window each. Each keeps its window while it lasts, also when it is changed or
// another goes; one taken away keeps it until it is out of sight.
Scope {
    id: scope
    required property var modelData
    readonly property var list: Widgets.on(modelData.name)
    property var found: ({})   // by key
    property var keys: []
    property int made: 0
    onListChanged: follow()
    Component.onCompleted: follow()

    function follow() {
        const next = {}, left = [...list], old = keys.filter(key => found[key]);
        const take = (key, fits) => { const at = left.findIndex(fits); if (at >= 0) next[key] = left.splice(at, 1)[0]; };
        old.forEach(key => take(key, widget => Widgets.same(widget, found[key])));
        old.filter(key => !next[key]).forEach(key => take(key, widget => widget.kind === found[key].kind));
        const added = left.map(widget => { const key = String(made++); next[key] = widget; return key; });
        found = next;
        if (added.length) keys = [...keys, ...added];
    }
    function drop(key) { if (!found[key]) keys = keys.filter(other => other !== key); }

    Variants {
        model: scope.keys
        WidgetWindow { screen: scope.modelData; desktop: scope }
    }
}
