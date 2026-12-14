pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The region screenshot (Print). The screens freeze, so menus and tooltips stay in the shot; a drag
// picks the region and on release grim copies it. The windows are bar/ScreenshotWindow.qml.
// Escape, a right click or a click that does not drag gives up.
Singleton {
    id: shot

    property bool open: false     // frozen, waiting for the drag
    property bool taking: false   // the shade is gone and grim reads the frozen screens
    property bool shown: false    // the windows exist: open, or the shade still going out
    property string screenName: ""   // where the drag started
    property rect region: Qt.rect(0, 0, 0, 0)   // in that screen's coordinates, whole logical pixels
    property point start

    function toggle() { open ? cancel() : show(); }
    function show() {
        if (shown) return;
        screenName = "";
        region = Qt.rect(0, 0, 0, 0);
        taking = false;
        open = true;
        shown = true;
    }
    function cancel() {   // the shade goes out with the spring, over the live screens
        if (taking) return;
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
        taking = true;
        later.restart();
    }

    property string geometry: ""
    // The shade has to be off the screen before grim reads it: a few frames, also on a slow one.
    Timer { id: later; interval: 100; onTriggered: grim.running = true }
    Process {
        id: grim
        // Compression 3: a 4K screen in ~0.3 s against ~0.8 s at grim's default 6, for a file 10 % bigger.
        command: ["sh", "-c", 'grim -g "$1" -l 3 - | wl-copy --type image/png', "sh", shot.geometry]
        onExited: {
            shot.open = false;
            shot.taking = false;
            shot.shown = false;
        }
    }
}
