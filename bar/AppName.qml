import QtQuick
import Quickshell.Hyprland
import qs.common

// Name of the app in use on this screen. Empty when there are no windows.
Label {
    id: appName
    required property var monitor

    // Last focused window of each workspace: { workspace id: window }
    property var lastFocused: ({})
    function remember() {
        const window = Hyprland.activeToplevel;
        if (window && window.workspace)
            lastFocused = Object.assign({}, lastFocused, { [window.workspace.id]: window });
    }
    Connections {
        target: Hyprland
        function onActiveToplevelChanged() { appName.remember(); }
    }
    Component.onCompleted: remember()

    readonly property var window: {
        const ws = monitor?.activeWorkspace;
        if (!ws) return null;
        const open = ws.toplevels.values;
        const last = lastFocused[ws.id];
        return open.includes(last) ? last : (open[0] ?? null);
    }

    color: parent?.barInk ?? Theme.text
    text: window?.wayland?.appId ? AppNames.of(window.wayland.appId) : ""
    visible: text !== ""
    font.weight: Theme.strongWeight
    elide: Text.ElideRight
}
