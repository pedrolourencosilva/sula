pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common.options
import qs.services

// The region screenshot (Print). The screen freezes, so menus and tooltips stay in the shot; a drag
// picks the region and on release grim copies it. The windows are modules/screenshot/ScreenshotWindow.qml.
// Escape, a right click or a click that does not drag gives up.
Singleton {
    id: shot

    property bool open: false     // frozen, waiting for the drag
    property bool taking: false   // the line is gone and grim reads the frozen screen
    property bool shown: false    // the windows exist: open, or the shade still going out
    // The frozen screen stays under the shot while it goes to the corner, or is drawn on: another picture would have the
    // shade in it, and come later.
    property bool lending: false
    function release() { if (lending) { lending = false; gone(); } }
    property string monitorName: ""   // where Print was pressed
    property string screenName: ""   // where the drag started
    property rect region: Qt.rect(0, 0, 0, 0)   // in that screen's coordinates, whole logical pixels
    property point start
    readonly property string folder: Options.screenshotFolder
    property string error: ""
    property bool direct: false   // let go with Shift: straight to the editor
    // The image, where it was on the screen, and whether that file is a saved one. Shot shows it.
    signal taken(string file, string screenName, rect region, bool saved, bool edit)
    signal grabbed(string screenName, rect region)   // before that: the screen was read, the file is on its way
    signal failed(string what)

    function setFolder(path) { return Options.set("screenshotFolder", path); }
    function resetFolder() { return Options.unset("screenshotFolder"); }

    signal starting()   // what must not be in the picture goes now
    function toggle() {
        if (open || locate.running) cancel();
        else if ((!shown || lending) && !grim.running) { starting(); locate.running = true; }   // the shot on its way goes, and its picture with it
    }

    function show(name) {
        if (shown) return;
        if (!Quickshell.screens.some(screen => screen.name === name)) return;
        monitorName = name;
        screenName = "";
        region = Qt.rect(0, 0, 0, 0);
        taking = false;
        open = true;
        shown = true;
    }
    function cancel() {   // the shade goes out with the spring, over the live screens
        if (taking && open) return;
        locate.running = false;
        open = false;
    }
    function gone() {   // from a window, when its shade is out
        if (open || lending) return;
        shown = false;
        taking = false;   // last: the line would be back for a moment
    }

    function begin(name, x, y) {
        screenName = name;
        start = Qt.point(Math.round(x), Math.round(y));
        region = Qt.rect(start.x, start.y, 0, 0);
    }
    function drag(x, y, width, height) {
        const cx = Math.round(Math.max(0, Math.min(width, x)));
        const cy = Math.round(Math.max(0, Math.min(height, y)));
        region = Qt.rect(Math.min(start.x, cx), Math.min(start.y, cy), Math.abs(cx - start.x), Math.abs(cy - start.y));
    }
    function end(screen, edit = false) {
        if (region.width < 2 || region.height < 2) { cancel(); return; }
        // grim takes the layout's logical coordinates.
        geometry = `${screen.x + region.x},${screen.y + region.y} ${region.width}x${region.height}`;
        error = "";
        direct = edit;
        taking = true;
        later.restart();
    }

    property string geometry: ""

    Process {
        id: locate
        command: ["hyprctl", "cursorpos", "-j"]
        stdout: StdioCollector {}
        onExited: exitCode => {
            if (exitCode !== 0) return;
            let point;
            try { point = JSON.parse(stdout.text); }
            catch (error) { return; }
            const screen = Quickshell.screens.find(screen =>
                point.x >= screen.x && point.x < screen.x + screen.width &&
                point.y >= screen.y && point.y < screen.y + screen.height);
            if (screen) shot.show(screen.name);
        }
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (!Quickshell.screens.some(screen => screen.name === shot.monitorName)) {
                shot.cancel();
                shot.lending = false;
                shot.gone();
            }
        }
    }
    // The line has to be off the screen before grim reads it: a few frames, also on a slow one.
    Timer { id: later; interval: 60; onTriggered: grim.running = true }
    Process {
        id: grim
        command: [Quickshell.shellPath("scripts/screenshot"), "geometry", shot.geometry]
        property string file: ""
        onStarted: file = ""
        stdout: SplitParser {
            onRead: line => {
                if (line !== "grabbed") { grim.file = line; return; }
                if (shot.direct) return;
                Cove.play("capture");
                shot.lending = true;
                shot.open = false;   // the shade goes out as the shot leaves
                shot.grabbed(shot.screenName, shot.region);
            }
        }
        onExited: code => {
            shot.error = ({ 0: "", 3: "save", 4: "copy", 5: "save-and-copy" })[code] ?? "capture";
            const file = grim.file;
            if (shot.open) {   // for the editor, or it failed
                if (file) Cove.play("capture");
                shot.lending = file !== "";
                shot.open = false;
            }
            if (shot.error !== "") shot.failed(shot.error);
            if (file) shot.taken(file, shot.screenName, shot.region, Options.screenshotSave && code !== 3, shot.direct);
            if (!Shot.still) shot.release();   // it is not on show
        }
    }

    // From scripts/screenshot, when it took one itself (Shift+Print). `where` is a screen's name or "x,y WxH".
    IpcHandler {
        target: "screenshot"
        function hide(): void { shot.starting(); }
        function taken(file: string, where: string, status: int): void {
            const error = ({ 0: "", 3: "save", 4: "copy", 5: "save-and-copy" })[status] ?? "capture";
            if (error !== "") shot.failed(error);
            const area = where.match(/^(-?\d+),(-?\d+) (\d+)x(\d+)$/);
            const screen = area ? Quickshell.screens.find(one => +area[1] >= one.x && +area[1] < one.x + one.width
                && +area[2] >= one.y && +area[2] < one.y + one.height)
                : Quickshell.screens.find(one => one.name === where);
            if (!screen || !file.startsWith("/")) return;
            const region = area ? Qt.rect(+area[1] - screen.x, +area[2] - screen.y, +area[3], +area[4])
                : Qt.rect(0, 0, screen.width, screen.height);
            shot.taken(file, screen.name, region, Options.screenshotSave && status !== 3, false);
        }
    }
}
