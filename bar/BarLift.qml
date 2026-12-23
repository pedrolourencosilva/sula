import QtQuick
import Quickshell.Hyprland
import qs.common

// The floating bar leaves by its edge while the windows of another workspace slide across it, and comes back as they
// settle (Pedro, 2026-12-23). Several changes in a row: it stays out until the last. `value`: 0 in its place, 1 out.
Spring {
    id: lift
    required property var monitor
    required property bool kept   // something is open in the bar
    readonly property bool on: WorkspaceSlide.wanted && (Place.upright ? WorkspaceSlide.sideways : WorkspaceSlide.vertical)
    readonly property int shown: monitor?.activeWorkspace?.id ?? 0
    property int before: 0
    onShownChanged: {
        const last = before;
        if (shown === 0) return;
        before = shown;
        if (last === 0 || !on || kept) return;
        if (!Hyprland.toplevels.values.some(w => w.workspace && (w.workspace.id === shown || w.workspace.id === last))) return;   // nothing crosses it
        target = 1;
        back.restart();
    }
    readonly property Timer back: Timer { interval: 0.65 * WorkspaceSlide.time; onTriggered: lift.target = 0 }
}
