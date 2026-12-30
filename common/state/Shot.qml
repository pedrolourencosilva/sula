pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// The screenshot that was just taken: it shrinks from where it was on the screen to a corner, and stays there for a
// moment (modules/screenshot/ShotPreview.qml). One at a time: a new one takes the place of the one before. Nothing exists while there is none.
Singleton {
    id: shot

    property string file: ""         // "" when there is none
    property bool saved: false       // false: only copied, and `file` is in memory, ours to delete
    property string screenName: ""
    property rect region             // where it was, on its screen
    property bool here: false        // it is on show, or on its way
    property bool leaving: false
    property bool held: false        // the pointer is on it, or its menu is open
    property bool editing: false     // it is in the editor (Sketch), and not in the corner
    property bool aloft: false       // its small copy is drawn, on its way to the corner
    property bool returning: false   // from the editor: its image is still there, to be taken over
    property rect origin             // where the editor takes it from
    // The screen is frozen under it while it moves or is drawn on (modules/screenshot/ShotBackdrop.qml).
    property bool settled: false     // in the corner
    property bool dimmed: false      // the editor's shade is there, or still going out
    readonly property bool still: here && !settled || editing || dimmed
    property bool backed: false      // that picture is on the screen, or there is none
    property int strip: 0            // of the screen, at the edge of the preview, that it leaves out
    onStillChanged: if (!still) { backed = false; Screenshot.release(); }
    property bool lent: false        // an app was given the file: it may still read it
    readonly property var screen: Quickshell.screens.find(one => one.name === screenName) ?? null
    readonly property string url: file ? "file://" + file.split("/").map(encodeURIComponent).join("/") : ""

    // The corner across from the bar, at the bottom when it can be: with an upright bar the notifications are at the top,
    // and the menus of the end of the bar come out at the bottom of its own side.
    readonly property bool atTop: Place.bar === "bottom"
    readonly property bool atLeft: Place.bar === "right"
    readonly property int margin: 16

    signal gone()   // at once, with no motion: it would be in the next picture

    property var loans: []   // what the apps were given, until the next shot
    Component.onCompleted: Quickshell.execDetached(["rm", "-rf", "--", Quickshell.env("XDG_RUNTIME_DIR") + "/sula-shots"])   // what a crash may have left

    property bool awaited: false     // it left for the corner before its file was there
    function show(file, screenName, region, saved, edit = false) {
        drop();
        awaited = file === "";
        if (Screenshot.lending) backed = true;
        if (loans.length) Quickshell.execDetached(["rm", "-f", "--", ...loans]);
        loans = [];
        shot.file = file;
        shot.screenName = screenName;
        shot.region = region;
        shot.saved = saved;
        leaving = false;
        returning = false;
        settled = false;
        strip = 0;
        if (edit) shot.edit();
        else here = true;
    }
    function leave() { if (here) leaving = true; }
    // To the editor, and back. The one in the corner stays until the editor has drawn it.
    function edit(from, height = 0) {
        if (!file || Sketch.open) return;
        strip = height;
        origin = from ?? region;
        editing = true;
        Sketch.start();
    }
    function editorReady() {
        if (!here) return;
        gone();
        here = false;
    }
    Connections {
        target: Sketch
        function onClosed(changed, crop) {
            if (!shot.editing) return;
            const ratio = Sketch.size.width / shot.region.width;
            if (changed) shot.region = Qt.rect(shot.region.x + crop.x / ratio, shot.region.y + crop.y / ratio, crop.width / ratio, crop.height / ratio);
            shot.held = false;
            shot.returning = true;
            shot.settled = false;
            shot.here = true;
            shot.editing = false;   // last: the picture under it stays
        }
    }
    function drop() {
        if (here) gone();
        if (editing) { editing = false; Sketch.cancel(); }
        here = false;
        leaving = false;
        held = false;
        awaited = false;
        if (file && !saved) {
            if (lent) loans.push(file);
            else Quickshell.execDetached(["rm", "-f", "--", file]);
        }
        file = "";
        lent = false;
    }

    // Pinned (Pins): the one in the corner stays until the pinned one is drawn in its place
    function pin(from) { Pins.add(file, screenName, from, region); }
    function pinned() { if (here) drop(); }

    readonly property var commands: saved ? ["Open", "Copy", "Show in folder", "", "Delete"] : ["Open", "Copy", "Save"]   // and Edit, which has a button of its own
    function run(command) {
        if (command === "Open") {
            lent = true;
            Launch.run(["xdg-open", file], "");
            leave();
        } else if (command === "Copy") {
            Quickshell.execDetached(["sh", "-c", 'exec wl-copy --type image/png < "$1"', "sh", file]);
            leave();
        } else if (command === "Show in folder") {
            // The file manager that is there marks the file; without one that can, the folder opens.
            Launch.run(["sh", "-c", 'busctl --user call org.freedesktop.FileManager1 /org/freedesktop/FileManager1 org.freedesktop.FileManager1 ShowItems ass 1 "$1" "" >/dev/null 2>&1 || exec xdg-open "$(dirname -- "$2")"',
                "sh", url, file], "");
            leave();
        } else if (command === "Save") {
            if (!keeper.running) keeper.running = true;
        } else if (command === "Delete") {   // to the trash when there is one
            Quickshell.execDetached(["sh", "-c", 'gio trash -- "$1" 2>/dev/null || rm -f -- "$1"', "sh", file]);
            leave();
        }
    }
    Process {
        id: keeper
        command: [Quickshell.shellPath("scripts/screenshot"), "keep", shot.file]
        stdout: StdioCollector { id: kept }
        onExited: code => {
            if (code !== 0) { shot.say("save"); return; }
            if (shot.saved || !shot.file) return;
            if (!shot.lent) Quickshell.execDetached(["rm", "-f", "--", shot.file]);
            shot.file = kept.text.trim();
            shot.saved = true;
        }
    }

    function say(what) {
        const text = ({
            "save": "It was copied, but it could not be saved to the folder.",
            "copy": "It was saved, but it could not be copied.",
            "edit": "The changes could not be saved.",
            "pin": "It could not be pinned."
        })[what] ?? "It could not be taken.";
        Quickshell.execDetached(["notify-send", "--app-name=Sula", "--hint=string:desktop-entry:org.quickshell", "Screenshot", text]);
    }

    Connections {
        target: Screenshot
        function onStarting() { if (!shot.editing) shot.drop(); }
        function onGrabbed(screenName, region) { if (!shot.editing) shot.show("", screenName, region, false); }
        function onFailed(what) {
            if (shot.awaited && what !== "save" && what !== "copy") shot.drop();   // there will be no file
            shot.say(what);
        }
        function onTaken(file, screenName, region, saved, edit) {
            if (shot.editing) {   // the whole screen, taken while drawing on another one: it has its file, and no preview
                if (!saved) Quickshell.execDetached(["rm", "-f", "--", file]);
                return;
            }
            if (!shot.awaited) { shot.show(file, screenName, region, saved, edit); return; }
            shot.awaited = false;
            shot.saved = saved;
            shot.file = file;
        }
    }
    Connections {   // its screen was unplugged
        target: Quickshell
        function onScreensChanged() { if ((shot.here || shot.editing) && !shot.screen) shot.drop(); }
    }
}
