import QtQuick
import Quickshell.Hyprland
import qs.common

// The floating bar leaves by its edge while the windows of another workspace slide across it, and comes back as they
// settle. Several changes in a row: it stays out until the last. `value`: 0 in its place, 1 out.
Spring {
    id: lift
    required property var monitor
    required property bool kept   // something is open in the bar
    readonly property bool on: WorkspaceSlide.wanted && (Place.upright ? WorkspaceSlide.sideways : WorkspaceSlide.vertical)
    readonly property string shown: monitor?.activeWorkspace?.name ?? ""   // not the id: named ones may all share one
    property string before: ""
    onShownChanged: {
        const last = before;
        if (shown === "") return;
        before = shown;
        if (last === "" || !on || kept) return;
        if (!Hyprland.toplevels.values.some(w => w.workspace && (w.workspace.name === shown || w.workspace.name === last))) return;   // nothing crosses it
        target = 1;
        back.restart();
    }
    readonly property Timer back: Timer { interval: 0.65 * WorkspaceSlide.time; onTriggered: lift.target = 0 }
}
