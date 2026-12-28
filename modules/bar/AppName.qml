import QtQuick
import Quickshell.Hyprland
import qs.common
import qs.pieces
import qs.services

// Name of the app in use on this screen. Empty when there are no windows.
Item {
    id: appName
    property real limit: 320   // the longest it gets
    required property var monitor

    // Last focused window of each workspace: { workspace name: window } (named workspaces may all share one id)
    property var lastFocused: ({})
    function remember() {
        const window = Hyprland.activeToplevel;
        if (window && window.workspace)
            lastFocused = Object.assign({}, lastFocused, { [window.workspace.name]: window });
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
        const last = lastFocused[ws.name];
        return open.includes(last) ? last : (open[0] ?? null);
    }

    readonly property color ink: parent?.barInk ?? Theme.text
    readonly property string text: window?.wayland?.appId ? AppNames.of(window.wayland.appId) : ""
    visible: text !== ""
    width: Place.upright ? Theme.barHeight : label.width
    height: Place.upright ? standing.implicitHeight : Theme.barHeight
    Label {
        id: label
        visible: !Place.upright
        width: Math.min(implicitWidth, appName.limit)
        height: parent.height
        text: appName.text
        color: appName.ink
        font.weight: Theme.strongWeight
        elide: Text.ElideRight
    }
    Standing {   // turned, on an upright bar
        id: standing
        visible: Place.upright
        text: appName.text
        color: appName.ink
        fontWeight: Theme.strongWeight
        limit: appName.limit
    }
}
