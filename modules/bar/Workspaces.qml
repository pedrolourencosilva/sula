import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.common
import qs.common.options
import qs.common.state
import qs.services

// One dot per workspace on this screen; the active one stretches into a pill. Options: numbers in place
// of the dots; the ones not open too; and those of all the displays, the same line on every bar, by number, as if they were one
// display: the pill is then the one in use, wherever it is.
Grid {   // one line, or one column on an upright bar
    columns: Place.upright ? 1 : 1000
    id: row
    required property var monitor   // this screen's HyprlandMonitor

    // A dot comes out of its place, and goes back into it, whatever brings it: a workspace, an option, or the line moving.
    // Only what is there as the bar starts is in place at once.
    property bool settled: false
    readonly property bool ready: ModuleOptions.ready
    onReadyChanged: if (ready) Qt.callLater(settle)
    Component.onCompleted: if (ready) Qt.callLater(settle)
    function settle() { settled = true; }
    component Turn: Spring {   // the other pieces of the bar follow it
        property bool counted: false
        moves: true
        onTargetChanged: if (!row.settled) snap()
        onRunningChanged: {
            if (running === counted) return;
            counted = running;
            Arrange.resizing += running ? 1 : -1;
        }
        Component.onDestruction: if (counted) Arrange.resizing--
    }
    Turn { id: figures; target: ModuleOptions.workspaceNumbers ? 1 : 0 }

    readonly property color ink: parent?.barInk ?? Theme.text
    property Item last: null   // the dot the pointer was last on, as in Tray

    // --- which ones ---

    // By number, or by name for the named ones, which may all share one id: these after the numbers, by name.
    function keyOf(workspace) { return workspace.id > 0 ? String(workspace.id) : /^[1-9]\d*$/.test(workspace.name) ? workspace.name /* new: its id is yet to come */ : "name:" + workspace.name; }
    readonly property var open: {
        const found = {};
        for (const w of Hyprland.workspaces.values) if (w.monitor && !w.name.startsWith("special")) found[keyOf(w)] = w;
        return found;
    }
    readonly property var keys: {
        const list = Object.keys(open).filter(key => ModuleOptions.allWorkspaces || open[key].monitor === monitor);
        if (ModuleOptions.emptyWorkspaces)
            for (const id of WorkspaceSlots.of(ModuleOptions.allWorkspaces ? null : monitor)) if (!open[id]) list.push(String(id));
        return sorted(list);
    }
    function sorted(list) {
        const place = key => Number(key) || Number.MAX_SAFE_INTEGER;
        return list.sort((a, b) => place(a) - place(b) || a.localeCompare(b));
    }
    readonly property string current: {
        const workspace = ModuleOptions.allWorkspaces ? Hyprland.focusedWorkspace : monitor?.activeWorkspace;
        return workspace ? keyOf(workspace) : "";
    }

    // No more than these, or the bar fills up: a part of the line, which moves only as the current one gets to its end. The dot
    // at an end with more behind it is a speck.
    readonly property int most: 10
    property int first: 0
    readonly property int from: Math.max(0, Math.min(first, keys.length - most))
    onKeysChanged: follow()
    onCurrentChanged: follow()
    function follow() {
        const at = keys.indexOf(current);
        if (at < 0) return;
        if (at < from + 1) first = Math.max(0, at - 1);
        else if (at > from + most - 2) first = Math.max(0, Math.min(keys.length - most, at - most + 2));
        else first = from;
    }

    readonly property var part: keys.slice(from, from + most)

    // --- the dots ---

    property var drawn: []   // those, and the ones still on their way out
    onPartChanged: drawn = sorted(part.concat(drawn.filter(key => !part.includes(key))))
    function sweep() {   // all at once: Qt.callLater keeps only the last of many calls
        const gone = [];
        for (let i = 0; i < repeater.count; i++) if (repeater.itemAt(i)?.gone) gone.push(repeater.itemAt(i).modelData);
        if (gone.length > 0) drawn = drawn.filter(key => !gone.includes(key));
    }

    readonly property int figure: Theme.fontSize + 3    // the pill of a number, across the bar
    // The middle of the figures, in the middle of the pill; and that in the middle of the text beside it (as TextLine and Icon)
    FontMetrics { id: line; font.family: Theme.fontFamily; font.pixelSize: Theme.badgeFontSize; font.weight: Theme.normalWeight; font.variableAxes: TextLine.cut(Theme.badgeFontSize) }
    readonly property real rise: Math.ceil(line.height) / 2 - line.ascent + TextLine.figures * Theme.badgeFontSize / 2

    Repeater {
        id: repeater
        model: ScriptModel { values: row.drawn }   // keeps the dots that stay

        Item {
            id: dot
            required property string modelData
            required property int index
            readonly property var workspace: row.open[modelData] ?? null
            readonly property bool lit: modelData === row.current
            readonly property bool urgent: workspace?.urgent ?? false
            readonly property bool full: (workspace?.toplevels.values.length ?? 0) > 0
            readonly property bool stays: row.part.includes(modelData)
            readonly property bool more: row.from > 0 && modelData === row.part[0]
                || row.from + row.most < row.keys.length && modelData === row.part[row.part.length - 1]
            readonly property bool numbered: ModuleOptions.workspaceNumbers && !more
            property bool born: false
            readonly property bool gone: born && !stays && !presence.running && presence.value === 0
            onGoneChanged: if (gone) Qt.callLater(row.sweep)
            Turn {
                id: presence
                target: dot.born && dot.stays ? 1 : 0
            }
            function arrive() { born = true; }
            Component.onCompleted: row.settled ? Qt.callLater(arrive) : arrive()   // later: a spring starts at its target
            readonly property real part: Math.max(0, presence.value)
            readonly property real space: (stretch.value + 6 - 3 * figures.value) * part
            width: Place.upright ? Theme.barHeight : space
            height: Place.upright ? space : Theme.barHeight
            opacity: Math.min(1, part) * push.shade

            Rectangle {
                id: shape
                x: (parent.width - width) / 2   // not anchors: they round, and it jumped a pixel as the spring ended
                y: (parent.height - height) / 2 - (Place.upright ? 0 : TextLine.rise * figures.value)
                readonly property real across: thick.value
                width: Place.upright ? across : stretch.value
                height: Place.upright ? stretch.value : across
                radius: Math.min(width, height) / 2
                scale: (1 + pulse.value) * push.factor * dot.part
                PressSpring { id: push; held: mouse.pressed; contentSize: stretch.value }
                color: dot.urgent ? BarTone.alert(row.ink)
                     : Qt.alpha(row.ink, strength.value)

                // Urgent is not only red: the dot swells once when it turns urgent.
                Spring { id: pulse; moves: true }
                Connections {
                    target: dot
                    function onUrgentChanged() { if (dot.urgent) { pulse.velocity = 5; pulse.start(); } }
                }
                readonly property real small: dot.more ? 3 : 8
                Spring {   // along the bar
                    id: stretch; moves: true
                    target: !dot.numbered ? (dot.lit ? 22 : shape.small)
                          : Place.upright ? (dot.lit ? row.figure + 4 : row.figure)
                          : Math.max(dot.lit ? row.figure + 4 : row.figure, Math.ceil(label.implicitWidth) + (dot.lit ? 12 : 8))
                }
                Spring {
                    id: thick; moves: true
                    target: !dot.numbered ? (dot.lit ? 8 : shape.small)
                          : Place.upright ? Math.max(row.figure, Math.ceil(label.implicitWidth) + 6) : row.figure
                }
                Spring {
                    id: strength
                    target: dot.lit ? row.ink.a
                          : dot.numbered ? Theme.highlight.a * ((dot.full ? 1 : 0) + (mouse.over ? 1 : 0))   // with windows, on a plate
                          : mouse.over ? Theme.dimmed.a : dot.more ? 0.32 : dot.full ? 0.55 : 0.22   // brighter with windows
                }
                Label {
                    id: label
                    font.pixelSize: Theme.badgeFontSize
                    x: (parent.width - width) / 2
                    y: (parent.height - height) / 2 + row.rise
                    visible: opacity > 0.01
                    opacity: shown.value
                    Spring { id: shown; target: dot.numbered ? 1 : 0 }
                    text: Number(dot.modelData) ? dot.modelData : dot.modelData.slice(5, 6).toUpperCase()
                    font.weight: dot.lit ? Theme.strongWeight : Theme.normalWeight
                    // On the pill, the opposite of it. With no windows, dimmed.
                    readonly property color rest: dot.full || mouse.over ? row.ink : Qt.alpha(row.ink, row.ink.a * Theme.dimmed.a)
                    readonly property color over: row.ink.hslLightness > 0.5 ? Qt.rgba(0, 0, 0, 1) : Qt.rgba(1, 1, 1, 1)
                    color: dot.urgent ? over : BarTone.between(rest, over, Math.max(0, Math.min(1, (strength.value - 2 * Theme.highlight.a) / (row.ink.a - 2 * Theme.highlight.a))))
                }
            }

            MouseArea {
                id: mouse
                // The dots touch, so only the first and the last can be wider to click: outwards.
                readonly property int before: dot.index === 0 ? -6 : 0
                readonly property int after: dot.index === repeater.count - 1 ? -6 : 0
                anchors { fill: parent; leftMargin: Place.upright ? 0 : before; rightMargin: Place.upright ? 0 : after; topMargin: Place.upright ? before : 0; bottomMargin: Place.upright ? after : 0 }
                hoverEnabled: true
                readonly property bool over: containsMouse || row.last === dot && (row.parent?.barLit ?? false)
                onContainsMouseChanged: if (containsMouse) row.last = dot
                onClicked: {
                    Cove.tap();
                    if (dot.workspace) dot.workspace.activate();
                    else Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = "${dot.modelData}" })` : `workspace ${dot.modelData}`);
                }
            }
        }
    }
}
