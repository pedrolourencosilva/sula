pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The choices made in the settings that have no file of their own, in ~/.config/kyma/options.json
// (watched, so it can also be edited by hand).
Singleton {
    // Both accept "none", "shelf" and "glass". Older docks called their glass "wallpaper".
    readonly property string dock: options.dock === "wallpaper" ? "glass" : options.dock
    readonly property alias switcher: options.switcher
    readonly property bool dockGlass: dock === "glass" || dock === "shelf"
    readonly property string tone: options.tone === "wallpaper" ? "wallpaper" : "dark"  // the bar and menus; older names are dark
    readonly property alias liquid: options.liquid       // what all of kyma is made of: liquid glass, or a solid colour
    // From 0 (solid) to 1. Each keeps its own: the colour starts solid, the liquid glass clear.
    readonly property real transparency: options.liquid ? options.transparency : options.solidTransparency
    readonly property alias blur: options.blur           // behind all of kyma's glass
    readonly property alias settings: options.settings   // themselves: "side" or "window"
    readonly property alias sounds: options.sounds       // Cove; scripts/cove reads it too

    function set(name, value) {
        show(name, value);
        file.save();
    }
    function show(name, value) {   // while dragging; set() keeps it
        options[name === "transparency" && !options.liquid ? "solidTransparency" : name] = value;
    }

    ChoicesFile {
        id: file
        path: Quickshell.env("HOME") + "/.config/kyma/options.json"
        values: () => ({ blur: options.blur, dock: options.dock, liquid: options.liquid, settings: options.settings, sounds: options.sounds,
            solidTransparency: options.solidTransparency, switcher: options.switcher, tone: options.tone, transparency: options.transparency })
        JsonAdapter {
            id: options
            property string dock: "none"
            property string switcher: "none"
            property string tone: "dark"
            property real transparency: 1        // of the liquid glass
            property real solidTransparency: 0   // and without it
            property bool blur: true
            property bool liquid: false
            property string settings: "side"
            property bool sounds: true
        }
    }
}
