pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Whether sula has never been used here: what the first person to open it finds is not what someone who has it set up
// already gets with an update. Read once, before anything is written.
Singleton {
    id: first
    readonly property bool fresh: [options, launches, dock, bar].every(file => file.text().trim() === "")
    component Kept: FileView {
        required property string name
        path: Quickshell.env("HOME") + "/.config/sula/" + name
        blockLoading: true
        printErrors: false
    }
    Kept { id: options; name: "options.json" }
    Kept { id: launches; name: "launches" }
    Kept { id: dock; name: "dock" }
    Kept { id: bar; name: "bar-layout.json" }

    // The dock stays open, over the windows, or its marks would look like decoration (Pedro, 2026-12-24)
    property bool begun: false
    function begin() {
        if (!fresh || begun || !Options.ready) return;
        begun = true;
        Options.set("dockAlwaysOpen", true);
    }
    Component.onCompleted: begin()
    Connections { target: Options; function onReadyChanged() { first.begin(); } }
}
