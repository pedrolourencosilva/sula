pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The options of the media item, in ~/.config/kyma/media.json (watched).
Singleton {
    property alias showArtist: options.showArtist   // the artist after the title, in the bar

    function set(name, value) {
        options[name] = value;
        file.writeAdapter();
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/kyma/media.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        JsonAdapter {
            id: options
            property bool showArtist: true
        }
    }
}
