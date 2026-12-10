import QtQuick
import Quickshell.Hyprland
import qs.common

// Name of the app in use on this screen. Empty when there are no windows.
Label {
    id: appName
    required property var monitor

    // To give another app a nicer name, add a line.
    readonly property var names: ({
        "zen": "Zen",
        "kitty": "Kitty",
        "com.anthropic.Claude": "Claude",
        "code": "VS Code",
        "obsidian": "Obsidian",
        "md.obsidian.Obsidian": "Obsidian",
        "spotifast": "Spotifast",
        "steam": "Steam",
        "brave-origin": "Brave",
        "org.pwmt.zathura": "Zathura",
        "com.stremio.Stremio": "Stremio",
        "heroic": "Heroic"
    })

    function prettyName(appClass) {
        if (names[appClass]) return names[appClass];
        if (appClass.startsWith("ski-")) return "Files";
        return appClass.replace(/^org\.(gnome|kde)\./, "");
    }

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

    text: prettyName(window?.wayland?.appId ?? "")
    visible: text !== ""
    font.weight: Theme.strongWeight
    elide: Text.ElideRight
}
