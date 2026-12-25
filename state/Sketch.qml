pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// What is being drawn on a screenshot (screenshot/ShotEditor.qml). Everything is in the pixels of the image. Each change is a whole
// new state, so that undo only goes back one: { marks, crop }.
Singleton {
    id: sketch

    property bool open: false
    property bool saving: false
    property size size                 // of the image
    property string tool: "arrow"      // crop, arrow, box, pen, text or blur
    property color ink: Theme.shotColors[0]
    property var states: [{ marks: [], crop: null }]
    property int at: 0
    readonly property var marks: states[at].marks
    readonly property rect crop: states[at].crop ?? Qt.rect(0, 0, size.width, size.height)
    readonly property bool canUndo: at > 0
    readonly property bool canRedo: at < states.length - 1
    readonly property string raw: Quickshell.env("XDG_RUNTIME_DIR") + "/sula-shot-edited.ppm"   // in memory, for a moment

    signal finish()   // the window has the picture to save
    signal closed(bool changed, rect crop)

    function start() {
        at = 0;   // first: what is drawn follows both
        states = [{ marks: [], crop: null }];
        tool = "arrow";
        saving = false;
        sure = false;
        open = true;
    }
    function put(state) {
        states = [...states.slice(0, at + 1), Object.assign({}, states[at], state)];
        at = states.length - 1;
    }
    function add(mark) { put({ marks: [...marks, mark] }); }
    function cut(area) { put({ crop: area }); }
    function undo() { if (canUndo && !saving) at--; }
    function redo() { if (canRedo && !saving) at++; }

    // With something drawn, the first time only asks (Pedro, 2026-12-25); a few seconds, or drawing on, take the question back
    property bool sure: false
    property real askedAt: 0
    onSureChanged: if (sure) { askedAt = Date.now(); doubt.restart(); }
    onAtChanged: sure = false
    onStatesChanged: sure = false
    Timer { id: doubt; interval: 4000; onTriggered: sketch.sure = false }
    function leave() {
        if (!open || saving) return;
        if (canUndo && !sure) sure = true;
        else if (!canUndo || Date.now() - askedAt > 400) cancel();   // a double press is not an answer
    }
    function cancel() { if (open && !saving) close(false); }
    function done() {
        if (!open || saving) return;
        if (!canUndo) { close(false); return; }
        saving = true;
        finish();
    }
    function close(changed) {
        const kept = changed ? crop : Qt.rect(0, 0, size.width, size.height);
        saving = false;
        open = false;
        closed(changed, kept);
    }
    function save(result, width, height) {   // from the window: the picture as it is now, and how much of it counts
        if (!result?.saveToFile(raw)) { saving = false; Shot.say("edit"); return; }
        writer.command = [Quickshell.shellPath("scripts/screenshot"), "edited", raw, Shot.file, String(width), String(height)];
        writer.running = true;
    }
    Process {
        id: writer
        onExited: code => {
            if (code !== 0) Shot.say(code === 4 ? "copy" : "edit");
            sketch.saving = false;
            if (code === 0 || code === 4) sketch.close(true);
        }
    }
}
