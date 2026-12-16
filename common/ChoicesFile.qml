import QtQuick
import Quickshell.Io

// A file of choices in JSON, read at the start and again when edited by hand. It is written by a
// FileView of its own, one write at a time: asked for another, FileView holds the whole shell until
// the first is on the disk (measured: up to 5 s with a busy one), and one that also reads at that
// moment may never say that it has finished.
FileView {
    id: file
    property var values: () => ({})   // what to keep
    property bool saving: false
    property bool again: false
    property string written: ""
    blockLoading: true
    watchChanges: true
    printErrors: false
    onFileChanged: if (!saving) reload()   // while it saves, the change is its own

    function save() {
        again = saving;
        if (saving) return;
        saving = true;
        const text = JSON.stringify(values(), null, 4) + "\n";
        written = text === written ? text + "\n" : text;   // given the same text, it would neither write nor say so
        writer.setText(written);
    }
    function finished() {
        saving = false;
        if (again) save();
    }
    readonly property FileView writer: FileView {
        path: file.path
        preload: false
        printErrors: false
        // Later, not from here: written again from its own signal, it loses the next one.
        onSaved: Qt.callLater(file.finished)
        onSaveFailed: Qt.callLater(file.finished)
    }
}
