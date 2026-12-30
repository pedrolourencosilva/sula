pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The screenshots pinned over the windows (modules/screenshot/ShotPins.qml), from the pin of the one that was just taken. Each has a copy
// of its own of the image, in memory: the shot goes on its way, to be saved or deleted. They go with the shell: Shot empties the folder as it starts.
Singleton {
    id: pins

    property var all: []      // { id, file, url, size, screenName, from, to }, and nothing of them changes: where each is, it knows itself
    property int count: 0
    property var coming: null
    readonly property string folder: Quickshell.env("XDG_RUNTIME_DIR") + "/sula-shots"

    // `from`: where its image is now, and `to` where it was taken, on that screen
    function add(file, screenName, from, to) {
        if (!file || coming || copier.running) return;
        const id = ++count, copy = folder + "/pin-" + id + ".png";
        coming = { id: id, file: copy, url: "file://" + copy.split("/").map(encodeURIComponent).join("/"), size: Qt.size(to.width, to.height),
            screenName: screenName, from: from, to: to };
        copier.command = ["sh", "-c", 'mkdir -p -m 700 -- "$1" && exec cp -- "$2" "$3"', "sh", folder, file, copy];
        copier.running = true;
    }
    Process {
        id: copier
        onExited: code => {
            const one = pins.coming;
            pins.coming = null;
            if (code === 0) pins.all = [...pins.all, one];
            else Shot.say("pin");
        }
    }
    function remove(id) {
        const one = all.find(pin => pin.id === id);
        if (!one) return;
        all = all.filter(pin => pin !== one);
        Quickshell.execDetached(["rm", "-f", "--", one.file]);
    }
    function copy(id) {
        const one = all.find(pin => pin.id === id);
        if (one) Quickshell.execDetached(["sh", "-c", 'exec wl-copy --type image/png < "$1"', "sh", one.file]);
    }
}
