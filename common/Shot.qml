pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The screenshot that was just taken: it shrinks from where it was on the screen to a corner, and stays there for a
// moment (bar/ShotPreview.qml). One at a time: a new one takes the place of the one before. Nothing exists while there is none.
Singleton {
    id: shot

    property string file: ""         // "" when there is none
    property bool saved: false       // false: only copied, and `file` is in memory, ours to delete
    property string screenName: ""
    property rect region             // where it was, on its screen
    property bool here: false        // it is on show, or on its way
    property bool leaving: false
    property bool held: false        // the pointer is on it, or its menu is open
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

    function show(file, screenName, region, saved) {
        drop();
        if (loans.length) Quickshell.execDetached(["rm", "-f", "--", ...loans]);
        loans = [];
        shot.file = file;
        shot.screenName = screenName;
        shot.region = region;
        shot.saved = saved;
        leaving = false;
        here = true;
    }
    function leave() { if (here) leaving = true; }
    function drop() {
        if (here) gone();
        here = false;
        leaving = false;
        held = false;
        if (file && !saved) {
            if (lent) loans.push(file);
            else Quickshell.execDetached(["rm", "-f", "--", file]);
        }
        file = "";
        lent = false;
    }

    readonly property var commands: saved ? ["Open", "Copy", "Show in folder", "", "Delete"] : ["Open", "Copy", "Save"]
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
            "copy": "It was saved, but it could not be copied."
        })[what] ?? "It could not be taken.";
        Quickshell.execDetached(["notify-send", "--app-name=Sula", "--hint=string:desktop-entry:org.quickshell", "Screenshot", text]);
    }

    Connections {
        target: Screenshot
        function onStarting() { shot.drop(); }
        function onFailed(what) { shot.say(what); }
        function onTaken(file, screenName, region, saved) { shot.show(file, screenName, region, saved); }
    }
    Connections {   // its screen was unplugged
        target: Quickshell
        function onScreensChanged() { if (shot.here && !shot.screen) shot.drop(); }
    }
}
