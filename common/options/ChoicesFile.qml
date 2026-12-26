import QtQuick
import Quickshell.Io

// Keep the reader separate. Starting another FileView write while one is in
// progress can block the whole shell, and sharing the reader can lose signals.
FileView {
    id: file
    property var values: null  // snapshot for existing JsonAdapter callers
    property var document: ({})
    property var pending: ({})
    property var writing: null
    property bool checking: false
    property bool changedDuringWrite: false
    property string written: ""
    property bool ready: false
    property string loadError: ""
    property string saveError: ""
    readonly property string error: loadError || saveError
    readonly property bool saving: checking || writing !== null || Object.keys(pending).length > 0
    readonly property var current: Object.assign(Object.create(null), document, writing, pending)

    blockLoading: true
    Component.onCompleted: text()
    watchChanges: true
    printErrors: false
    onFileChanged: {
        if (writing !== null) changedDuringWrite = true;
        else reload();
    }
    onLoadFailed: reason => failed(reason)
    onLoaded: parse(text())

    function failed(reason, beforeWrite) {
        if (reason === FileViewError.FileNotFound) accept({}, beforeWrite);
        else reject("read");
    }

    function parse(source, beforeWrite) {
        let data;
        try {
            data = JSON.parse(source);
        } catch (_) {
            reject("invalid");
            return;
        }
        if (data && typeof data === "object" && !Array.isArray(data)) accept(data, beforeWrite);
        else reject("invalid");
    }

    function reject(reason) {
        loadError = reason;
        checking = false;
        pending = {};
    }

    function accept(data, beforeWrite) {
        document = data;
        loadError = "";
        ready = true;
        if (!beforeWrite || !checking) return;
        checking = false;
        writing = pending;
        pending = {};
        const output = JSON.stringify(current, null, 4) + "\n";
        // FileView skips identical text without signalling completion.
        written = output === written ? output + "\n" : output;
        writer.setText(written);
    }

    // Merge only committed keys into a fresh read. Undefined removes a key.
    function save(patch) {
        if (!ready || loadError) return false;
        pending = Object.assign({}, pending, patch ?? values());
        Qt.callLater(flush);
        return true;
    }

    function flush() {
        if (!saving || checking || writing !== null) return;
        checking = true;
    }

    function finished(ok) {
        if (ok) document = Object.assign(Object.create(null), document, writing);
        saveError = ok ? "" : "write";
        writing = null;
        if (saving) {
            flush();
            return;
        }
        if (changedDuringWrite || !ok) reload();
        changedDuringWrite = false;
    }

    // Reading through the wallpaper adapter here would undo its pending edits.
    readonly property FileView preflight: FileView {
        path: file.checking ? file.path : ""
        printErrors: false
        onLoaded: file.parse(text(), true)
        onLoadFailed: reason => file.failed(reason, true)
    }

    readonly property FileView writer: FileView {
        path: file.path
        preload: false
        atomicWrites: true
        printErrors: false
        // Writing directly from the completion signal loses the next one.
        onSaved: Qt.callLater(file.finished, true)
        onSaveFailed: Qt.callLater(file.finished, false)
    }
}
