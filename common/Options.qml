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
    readonly property alias tone: options.tone           // the bar and menus: "graphite", "slate" or "wallpaper"
    readonly property alias transparency: options.transparency   // theirs, from 0 (solid) to 1
    readonly property alias liquid: options.liquid       // liquid glass in the bar and menus, as in the dock
    readonly property alias light: options.light         // that glass in its light mode, with dark text
    readonly property alias blur: options.blur           // behind all of kyma's glass
    readonly property alias settings: options.settings   // themselves: "side" or "window"
    readonly property alias sounds: options.sounds       // Cove; scripts/cove reads it too

    function set(name, value) {
        options[name] = value;
        file.save();
    }
    function show(name, value) { options[name] = value; }   // while dragging; set() keeps it

    ChoicesFile {
        id: file
        path: Quickshell.env("HOME") + "/.config/kyma/options.json"
        values: () => ({ blur: options.blur, dock: options.dock, light: options.light, liquid: options.liquid, settings: options.settings, sounds: options.sounds,
            switcher: options.switcher, tone: options.tone, transparency: options.transparency })
        JsonAdapter {
            id: options
            property string dock: "none"
            property string switcher: "none"
            property string tone: "graphite"
            property real transparency: 1
            property bool blur: true
            property bool liquid: false
            property bool light: false
            property string settings: "side"
            property bool sounds: true
        }
    }
}
