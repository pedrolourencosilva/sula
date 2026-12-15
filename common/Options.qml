pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The choices made in the settings that have no file of their own, in ~/.config/kyma/options.json
// (watched, so it can also be edited by hand).
Singleton {
    readonly property alias dock: options.dock           // behind the dock's icons: "none" or "wallpaper"
    readonly property alias switcher: options.switcher   // behind the window switcher: "none" or "glass"
    readonly property alias sounds: options.sounds       // Cove; scripts/cove reads it too

    function set(name, value) {
        options[name] = value;
        file.writeAdapter();
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/kyma/options.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        JsonAdapter {
            id: options
            property string dock: "none"
            property string switcher: "none"
            property bool sounds: true
        }
    }
}
