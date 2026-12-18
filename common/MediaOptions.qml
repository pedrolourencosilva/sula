pragma Singleton
import QtQuick
import Quickshell

// The options of the media item, in ~/.config/sula/media.json (watched).
Singleton {
    readonly property bool showArtist: file.current.showArtist !== false
    readonly property alias ready: file.ready
    readonly property alias saving: file.saving
    readonly property alias error: file.error

    function set(name, value) {
        return name === "showArtist" && typeof value === "boolean" && file.save({ showArtist: value });
    }

    function reset() { return file.save({ showArtist: undefined }); }

    ChoicesFile {
        id: file
        path: Quickshell.env("HOME") + "/.config/sula/media.json"
    }
}
