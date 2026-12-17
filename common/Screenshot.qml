pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The region screenshot (Print). The screen freezes, so menus and tooltips stay in the shot; a drag
// picks the region and on release grim copies it. The windows are bar/ScreenshotWindow.qml.
// Escape, a right click or a click that does not drag gives up.
Singleton {
    id: shot

    property bool open: false     // frozen, waiting for the drag
    property bool taking: false   // the shade is gone and grim reads the frozen screens
    property bool shown: false    // the windows exist: open, or the shade still going out
    property string monitorName: ""   // where Print was pressed
    property string screenName: ""   // where the drag started
    property rect region: Qt.rect(0, 0, 0, 0)   // in that screen's coordinates, whole logical pixels
    property point start
    readonly property string folder: Options.screenshotFolder
    property string error: ""

    function setFolder(path) { return Options.set("screenshotFolder", path); }
    function resetFolder() { return Options.unset("screenshotFolder"); }

    function toggle() {
        if (open || locate.running) cancel();
        else if (!shown) locate.running = true;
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
        if (taking) return;
        locate.running = false;
        open = false;
    }
    function gone() {   // from a window, when its shade is out
        if (!open) shown = false;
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
    function end(screen) {
        if (region.width < 2 || region.height < 2) { cancel(); return; }
        // grim takes the layout's logical coordinates.
        geometry = `${screen.x + region.x},${screen.y + region.y} ${region.width}x${region.height}`;
        error = "";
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
                shot.gone();
            }
        }
    }
    // The shade has to be off the screen before grim reads it: a few frames, also on a slow one.
    Timer { id: later; interval: 100; onTriggered: grim.running = true }
    Process {
        id: grim
        command: [Quickshell.shellPath("scripts/screenshot"), "geometry", shot.geometry]
        onExited: code => {
            shot.error = ({ 0: "", 3: "save", 4: "copy", 5: "save-and-copy" })[code] ?? "capture";
            if (code === 0 || code === 3) Cove.play("capture");
            shot.open = false;
            shot.taking = false;
            shot.shown = false;
        }
    }
}
