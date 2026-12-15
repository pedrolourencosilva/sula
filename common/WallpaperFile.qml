pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Which image is the wallpaper, and the options about it: what kyma and the process that draws it
// (wallpaper.qml) share. Both files are watched, so a change in one shows in the other.
Singleton {
    id: wallpaper

    readonly property string state: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/kyma"
    readonly property string path: chosen.text().replace(/\n$/, "")
    function set(path) { chosen.setText(path + "\n"); }

    // The options, in ~/.config/kyma/wallpaper.json
    property alias folder: options.folder           // "" = Wallpapers, in the folder of the pictures
    property alias transition: options.transition   // "fade" or "none"
    property alias colors: options.colors           // whether the colours of the programs follow it

    FileView {
        id: chosen
        path: wallpaper.state + "/wallpaper"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    function setOption(name, value) {
        options[name] = value;
        saved.writeAdapter();
    }

    FileView {
        id: saved
        path: Quickshell.env("HOME") + "/.config/kyma/wallpaper.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        JsonAdapter {
            id: options
            property string folder: ""
            property string transition: "fade"
            property bool colors: true
        }
    }
}
