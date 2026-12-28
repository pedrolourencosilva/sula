import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.common
import qs.common.options
import qs.common.state
import qs.services

// One dot per workspace on this screen, smaller with no windows; the active one stretches into a pill. Options: numbers in place
// of the dots; the ones not open too; and those of all the displays, the same line on every bar, by number, as if they were one
// display: the pill is then the one in use, wherever it is.
Grid {   // one line, or one column on an upright bar
    columns: Place.upright ? 1 : 1000
    id: row
    required property var monitor   // this screen's HyprlandMonitor

    // What an option brings comes out of its place, and goes back, as it is switched. Otherwise it is there at once.
    property bool settled: false
    component Turn: Spring {
        id: turn
        property bool on: false
        property bool counted: false
        readonly property real part: Math.max(0, value)
        readonly property bool there: on || value > 0.01
        moves: true
        target: on ? 1 : 0
        onTargetChanged: if (!row.settled || !(Arrange.editing || Arrange.tuning)) snap()
        onRunningChanged: {   // the other pieces follow
            if (running === counted) return;
            counted = running;
            Arrange.resizing += running ? 1 : -1;
        }
        Component.onDestruction: if (counted) Arrange.resizing--
    }
    Turn { id: others; on: ModuleOptions.allWorkspaces }
    Turn { id: vacant; on: ModuleOptions.emptyWorkspaces }
    Turn { id: figures; on: ModuleOptions.workspaceNumbers }
    Component.onCompleted: Qt.callLater(() => row.settled = true)

    readonly property color ink: parent?.barInk ?? Theme.text

    // --- which ones ---

    // By number, or by name for the named ones, which may all share one id: these after the numbers, by name.
    function keyOf(workspace) { return workspace.id > 0 ? String(workspace.id) : "name:" + workspace.name; }
    readonly property var open: {
        const found = {};
        for (const w of Hyprland.workspaces.values) if (w.monitor && !w.name.startsWith("special")) found[keyOf(w)] = w;
        return found;
    }
    readonly property var keys: {
        const list = Object.keys(open).filter(key => others.there || open[key].monitor === monitor);
        if (vacant.there)
            for (const id of WorkspaceSlots.of(others.there ? null : monitor)) if (!open[id]) list.push(String(id));
        return list.sort((a, b) => (Number(a) || Infinity) - (Number(b) || Infinity) || a.localeCompare(b));
    }
    readonly property string current: {
        const workspace = others.on ? Hyprland.focusedWorkspace : monitor?.activeWorkspace;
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

    // --- the dots ---

    readonly property int figure: Theme.fontSize + 5    // the pill of a number, across the bar

    Repeater {
        id: repeater
        model: ScriptModel { values: row.keys.slice(row.from, row.from + row.most) }   // keeps the dots that stay

        Item {
            id: dot
            required property string modelData
            required property int index
            readonly property var workspace: row.open[modelData] ?? null
            readonly property bool lit: modelData === row.current
            readonly property bool urgent: workspace?.urgent ?? false
            readonly property bool full: (workspace?.toplevels.values.length ?? 0) > 0
            readonly property bool more: index === 0 && row.from > 0 || index === row.most - 1 && row.from + row.most < row.keys.length
            readonly property bool numbered: figures.on && !more
            readonly property real part: !workspace ? vacant.part : workspace.monitor === row.monitor ? 1 : others.part
            readonly property real space: (stretch.value + 6 - 4 * figures.part) * part
            width: Place.upright ? Theme.barHeight : space
            height: Place.upright ? space : Theme.barHeight
            opacity: Math.min(1, part)

            Rectangle {
                id: shape
                anchors { centerIn: parent; alignWhenCentered: false }   // or an odd size sits half a pixel off
                readonly property real across: thick.value
                width: Place.upright ? across : stretch.value
                height: Place.upright ? stretch.value : across
                radius: Math.min(width, height) / 2
                scale: (1 + pulse.value) * push.factor * dot.part
                PressSpring { id: push; held: mouse.pressed; contentSize: stretch.value }
                color: dot.urgent ? BarTone.alert(row.ink)
                     : Qt.alpha(row.ink, strength.value)

                // Urgent is not only red: the dot swells once when it turns urgent.
                Spring { id: pulse }
                Connections {
                    target: dot
                    function onUrgentChanged() { if (dot.urgent) { pulse.velocity = 5; pulse.start(); } }
                }
                readonly property real small: dot.more ? 3 : dot.full || dot.lit ? 8 : 5
                Spring {   // along the bar
                    id: stretch; moves: true
                    target: !dot.numbered ? (dot.lit ? 22 : shape.small)
                          : Place.upright ? (dot.lit ? row.figure + 6 : row.figure)
                          : Math.max(dot.lit ? row.figure + 7 : row.figure - 2, Math.ceil(label.implicitWidth) + (dot.lit ? 14 : 8))
                }
                Spring {
                    id: thick; moves: true
                    target: !dot.numbered ? (dot.lit ? 8 : shape.small)
                          : Place.upright ? Math.max(row.figure, Math.ceil(label.implicitWidth) + 8) : row.figure
                }
                Spring {
                    id: strength
                    target: dot.lit ? row.ink.a
                          : dot.numbered ? (mouse.containsMouse ? Theme.highlight.a : 0)
                          : mouse.containsMouse ? Theme.dimmed.a : 0.32
                }
                Label {
                    id: label
                    anchors { centerIn: parent; alignWhenCentered: false }
                    visible: opacity > 0.01
                    opacity: shown.value
                    Spring { id: shown; target: dot.numbered ? 1 : 0 }
                    text: Number(dot.modelData) ? dot.modelData : dot.modelData.slice(5, 6).toUpperCase()
                    font.weight: dot.lit ? Theme.strongWeight : Theme.normalWeight
                    // On the pill, the opposite of it. With no windows, dimmed.
                    readonly property color rest: dot.full || mouse.containsMouse ? row.ink : Qt.alpha(row.ink, row.ink.a * Theme.dimmed.a)
                    readonly property color over: row.ink.hslLightness > 0.5 ? Qt.rgba(0, 0, 0, 1) : Qt.rgba(1, 1, 1, 1)
                    color: dot.urgent ? over : BarTone.between(rest, over, Math.max(0, Math.min(1, (strength.value - Theme.highlight.a) / (row.ink.a - Theme.highlight.a))))
                }
            }

            MouseArea {
                id: mouse
                // The dots touch, so only the first and the last can be wider to click: outwards.
                readonly property int before: dot.index === 0 ? -6 : 0
                readonly property int after: dot.index === repeater.count - 1 ? -6 : 0
                anchors { fill: parent; leftMargin: Place.upright ? 0 : before; rightMargin: Place.upright ? 0 : after; topMargin: Place.upright ? before : 0; bottomMargin: Place.upright ? after : 0 }
                hoverEnabled: true
                onClicked: {
                    Cove.tap();
                    if (dot.workspace) dot.workspace.activate();
                    else Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = "${dot.modelData}" })` : `workspace ${dot.modelData}`);
                }
            }
        }
    }
}
